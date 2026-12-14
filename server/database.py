import os

from dotenv import load_dotenv
from sqlalchemy import create_engine, event, make_url
from sqlalchemy.orm import declarative_base, sessionmaker

load_dotenv()

DATABASE_URL = os.getenv("DATABASE_URL", "").strip()

if not DATABASE_URL:
    raise ValueError("DATABASE_URL is not set in the .env file")

# Supabase already pools connections. Avoid multiplying idle sessions across
# serverless workers and keep database sockets short-lived.
options = {}
url = make_url(DATABASE_URL)
if url.get_backend_name() == "postgresql":
    options["connect_args"] = {"connect_timeout": 10}
    if os.getenv("VERCEL") or (url.host or "").endswith((".supabase.co", ".supabase.com")):
        options["connect_args"]["sslmode"] = "require"
    if os.getenv("VERCEL"):
        from sqlalchemy.pool import NullPool
        options["poolclass"] = NullPool
engine = create_engine(DATABASE_URL, pool_pre_ping=True, hide_parameters=True, **options)

SessionLocal = sessionmaker(
    autocommit=False,
    autoflush=False,
    bind=engine,
)

Base = declarative_base()


@event.listens_for(Base.metadata, "after_create")
def secure_new_tables(metadata, connection, tables, **kwargs):
    # Only the API owner reads FitFlow data. Deny direct Data API access.
    if connection.dialect.name != "postgresql":
        return
    for table in tables:
        name = connection.dialect.identifier_preparer.format_table(table)
        connection.exec_driver_sql(f"ALTER TABLE {name} ENABLE ROW LEVEL SECURITY")


def get_db():
    db = SessionLocal()

    try:
        yield db
    finally:
        db.close()
