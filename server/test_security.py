"""Exercise the deployed API configuration against an isolated SQLite DB."""
import os
import unittest
from unittest.mock import patch

from fastapi.testclient import TestClient
from sqlalchemy import create_engine, make_url
from sqlalchemy.pool import NullPool
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

with patch.dict(os.environ, DATABASE_URL="sqlite://", FIREBASE_PROJECT_ID="test-project", VERCEL="1"):
    from auth import verify_firebase_token
    from database import Base, connection_options, get_db
    from main import app
    from models import User


class ConnectionTest(unittest.TestCase):
    @patch.dict(os.environ, VERCEL="1")
    def test_neon_tls_and_pooling(self):
        url = make_url("postgresql://ep-example-pooler.ap-southeast-2.aws.neon.tech/neondb?sslmode=disable")
        options = connection_options(url)
        self.assertIs(options["poolclass"], NullPool)
        self.assertEqual(options["connect_args"]["sslmode"], "verify-full")
        self.assertTrue(os.path.isfile(options["connect_args"]["sslrootcert"]))
        self.assertEqual(connection_options(make_url("sqlite://")), {})


class SecurityTest(unittest.TestCase):
    def setUp(self):
        engine = create_engine("sqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool)
        self.addCleanup(engine.dispose)
        Base.metadata.create_all(engine)
        sessions = sessionmaker(bind=engine)
        with sessions.begin() as db:
            for uid in ["one", "two"]:
                db.add(User(firebase_uid=uid, email=f"{uid}@example.org"))

        def local_db():
            with sessions() as db:
                yield db

        app.dependency_overrides[get_db] = local_db
        self.addCleanup(app.dependency_overrides.clear)
        self.client = TestClient(app)
        self.addCleanup(self.client.close)

    def sign_in(self, uid):
        app.dependency_overrides[verify_firebase_token] = lambda: {"uid": uid}

    def test_public_surface(self):
        for path in ["/docs", "/redoc", "/openapi.json"]:
            self.assertEqual(self.client.get(path).status_code, 404)
        self.assertEqual(self.client.get("/ready").json(), {"status": "ready"})
        for path in ["/me", "/profile", "/health/bmi", "/health/calories", "/weight/history",
                     "/water/history", "/workouts", "/notifications"]:
            response = self.client.get(path)
            self.assertEqual(response.status_code, 401, path)
            self.assertEqual(response.headers["cache-control"], "no-store")
        self.assertEqual(self.client.post("/v2/sync", json=[]).status_code, 401)

    def test_account_boundaries(self):
        cases = [
            ("/weight", "/weight/history", {"weight": 70, "notes": "private"}),
            ("/water", "/water/history", {"amount_ml": 200}),
            ("/health/bmi", "/health/bmi", {"weight": 70, "height_cm": 170}),
            ("/health/calories", "/health/calories", {
                "age": 30, "gender": "Male", "height_cm": 170, "weight_kg": 70,
                "activity_level": "Sedentary", "goal": "Maintain",
            }),
            ("/workouts", "/workouts", {
                "split": "Upper", "workout_day": "Monday", "workout_date": "2026-01-05",
                "exercises": [{"name": "Row", "sets": 3, "reps": 10}],
            }),
        ]
        for path, history, body in cases:
            with self.subTest(path=path):
                self.sign_in("one")
                self.assertEqual(self.client.post(path, json=body).status_code, 200)
                original = self.client.get(history)
                self.assertEqual(original.headers["cache-control"], "no-store")
                record = original.json()[0]
                url = f"{path}/{record['id']}"
                self.sign_in("two")
                self.assertEqual(self.client.get(history).json(), [])
                self.assertEqual(self.client.put(url, json=body).status_code, 404)
                self.assertEqual(self.client.delete(url).status_code, 404)
                self.sign_in("one")
                self.assertEqual(self.client.get(history).json(), [record])

    def test_errors_do_not_include_private_values(self):
        self.sign_in("one")
        invalid = self.client.post("/weight", json={"weight": "private"})
        self.assertEqual(invalid.status_code, 422)
        self.assertNotIn("private", invalid.text)
        with patch("sqlalchemy.orm.Session.commit", side_effect=SQLAlchemyError("private")):
            failed = self.client.post("/workouts", json={
                "split": "Upper", "workout_day": "Monday", "workout_date": "2026-01-05",
                "exercises": [{"name": "Row", "sets": 3, "reps": 10}],
            })
        self.assertEqual(failed.status_code, 503)
        self.assertNotIn("private", failed.text)
        self.assertEqual(self.client.get("/workouts").json(), [])
