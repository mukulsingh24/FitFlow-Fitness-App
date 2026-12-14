"""Local-only API tests. No live database, Firebase credentials or network required."""
import os
import base64
import json
import time
from datetime import datetime, timedelta, timezone

from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding, rsa
import unittest
from unittest.mock import patch

from fastapi import FastAPI
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

with patch.dict(os.environ, DATABASE_URL="sqlite://", FIREBASE_PROJECT_ID="test-project"):
    from database import Base, get_db
    from auth import verify_firebase_token
    from journal import router
    from models import User, Notification


class ApiTest(unittest.TestCase):
    def setUp(self):
        engine = create_engine("sqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool)
        self.addCleanup(engine.dispose)
        Base.metadata.create_all(engine)
        sessions = sessionmaker(bind=engine)
        with sessions.begin() as db:
            db.add_all([User(id=i, firebase_uid=str(i), email=f"{i}@example.org") for i in [1, 2]])
            db.add(Notification(user_id=1, title="test", message="hello", type="welcome"))

        def database():
            with sessions() as db:
                yield db

        app = FastAPI()
        app.include_router(router)
        self.overrides = app.dependency_overrides
        self.overrides[get_db] = database
        self.client = TestClient(app)
        self.addCleanup(self.client.close)
        self.uid = "1"
        self.overrides[verify_firebase_token] = lambda: {"uid": self.uid}
        self.item = dict(key="test", revision=100, payload={
            "kind": "meal", "day": "2026-12-10", "name": "Roti", "slot": "Dinner",
            "planned": True, "qty": 2, "kcal": 102, "protein": 4, "carbs": 21.6,
            "fat": 0.8, "unit": "40 g", "source": "Indian",
        })

    def sync(self, *items):
        return self.client.post("/v2/sync", json=list(items))

    def test_scoping(self):
        self.assertEqual(self.sync(self.item).json(), [self.item])
        self.uid = "2"
        self.assertEqual(self.sync().json(), [])
        self.assertEqual(self.client.patch("/notifications/1/read").status_code, 404)
        self.uid = "1"
        self.assertTrue(self.client.patch("/notifications/1/read").json()["is_read"])
        del self.overrides[verify_firebase_token]
        self.assertEqual(self.sync().status_code, 401)

    def test_stale_device_cannot_restore_deleted_data(self):
        self.sync(self.item)
        tombstone = dict(key="test", revision=101, payload=None)
        self.sync(tombstone)
        self.assertEqual(self.sync(self.item).json(), [tombstone])

    def test_measure_and_target(self):
        measure = dict(key="arm", revision=45, payload=dict(
            kind="measure", metric="Arm", day="2026-12-10", cm=35))
        goal = dict(key="goals", revision=47, payload=dict(
            kind="goals", kcal=2200, protein=100, fat=75, carbs=300, diet="Any",
            focus="Fitness", sessions=4))
        self.assertCountEqual(self.sync(measure, goal).json(), [measure, goal])

    def test_rejects_bad_data_before_writing(self):
        for change in [dict(qty=-1), dict(protein=-5), dict(day="bad"), dict(user_id=2)]:
            invalid = dict(self.item, payload={**self.item["payload"], **change})
            self.assertEqual(self.sync(self.item, invalid).status_code, 422)
        self.assertEqual(self.sync().json(), [])

class TokenTest(unittest.TestCase):
    def test_firebase_verification_with_local_certificate(self):
        # No production credentials, token or user data are involved.
        from fastapi import HTTPException
        from auth import PROJECT_ID

        private = rsa.generate_private_key(public_exponent=65537, key_size=2048)
        now = datetime.now(timezone.utc)
        issuer = x509.Name([x509.NameAttribute(x509.NameOID.COMMON_NAME, "Test CA")])
        cert = (x509.CertificateBuilder().subject_name(issuer).issuer_name(issuer)
                .public_key(private.public_key()).serial_number(1)
                .not_valid_before(now - timedelta(days=1))
                .not_valid_after(now + timedelta(days=1))
                .sign(private, hashes.SHA256()))

        def encode(b):
            return base64.urlsafe_b64encode(b).rstrip(b"=")

        def signed(**overrides):
            stamp = int(time.time())
            claims = {"sub": "abc", "auth_time": stamp, "iat": stamp, "exp": stamp+600,
                      "iss": f"https://securetoken.google.com/{PROJECT_ID}",
                      "aud": PROJECT_ID, **overrides}
            raw = b".".join(encode(json.dumps(o).encode()) for o in (
                {"alg": "RS256", "kid": "test"}, claims))
            signature = private.sign(raw, padding.PKCS1v15(), hashes.SHA256())
            return "Bearer " + (raw + b"." + encode(signature)).decode()

        with patch("auth.cert_request") as request:
            response = request.return_value.return_value
            response.status = 200
            response.data = json.dumps({
                "test": cert.public_bytes(serialization.Encoding.PEM).decode()
            }).encode()
            self.assertEqual(verify_firebase_token(signed())["uid"], "abc")
            for bad in [dict(aud="other"), dict(iss="other"), dict(sub=""), dict(exp=1)]:
                with self.assertRaises(HTTPException) as error:
                    verify_firebase_token(signed(**bad))
                self.assertEqual(error.exception.status_code, 401)
