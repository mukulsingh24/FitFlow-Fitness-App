import os

from dotenv import load_dotenv
from sqlalchemy import create_engine
from sqlalchemy.orm import declarative_base, sessionmaker

load_dotenv()

DATABASE_URL = os.getenv("DATABASE_URL", "").strip()

if not DATABASE_URL:
    raise ValueError("DATABASE_URL is not set in the .env file")

# Supabase already pools connections. Avoid multiplying idle sessions across
# serverless workers and keep database sockets short-lived.
options = {}
if os.getenv("VERCEL") and DATABASE_URL.startswith("postgres"):
    from sqlalchemy.pool import NullPool
    options = dict(poolclass=NullPool, connect_args={"sslmode": "require", "connect_timeout": 10})
engine = create_engine(DATABASE_URL, pool_pre_ping=True, **options)

SessionLocal = sessionmaker(
    autocommit=False,
    autoflush=False,
    bind=engine,
)

Base = declarative_base()


def get_db():
    db = SessionLocal()

    try:
        yield db
    finally:
        db.close()