"""Verify Firebase ID tokens without giving the API Firebase admin privileges."""
import json
import os
from pathlib import Path
from threading import local
from time import time

import cachecontrol
import requests
from fastapi import Header, HTTPException
from google.auth import jwt
from google.auth.transport.requests import Request
from google.oauth2 import id_token


def project_id():
    if value := os.getenv("FIREBASE_PROJECT_ID", "").strip():
        return value
    if os.getenv("VERCEL"):
        raise ValueError("FIREBASE_PROJECT_ID is required")
    # Existing local and Render configurations still work.
    raw = os.getenv("FIREBASE_CREDENTIALS")
    if not raw:
        raw = Path(__file__).with_name("firebase-service-account.json").read_text()
    return json.loads(raw)["project_id"]


PROJECT_ID = project_id()
_local = local()


def cert_request():
    if not hasattr(_local, "request"):
        _local.request = Request(session=cachecontrol.CacheControl(requests.Session()))
    return _local.request


def verify_firebase_token(authorization: str | None = Header(None)):
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(401, "Firebase sign-in required")
    token = authorization[7:]
    try:
        header = jwt.decode_header(token)
        if header.get("alg") != "RS256" or not header.get("kid"):
            raise ValueError("Missing signing key")
        # Google verifies the signature, expiry, issued-at timestamp and audience.
        claims = id_token.verify_firebase_token(token, cert_request(), audience=PROJECT_ID)
        uid = claims["sub"]
        if (
            claims["iss"] != f"https://securetoken.google.com/{PROJECT_ID}"
            or not isinstance(uid, str) or not 1 <= len(uid) <= 128
            or not isinstance(claims["auth_time"], (int, float))
            or claims["auth_time"] > time()
        ):
            raise ValueError("Unexpected Firebase claims")
        return {**claims, "uid": uid}
    except Exception:
        raise HTTPException(401, "Invalid or expired Firebase token") from None
