import os

from dotenv import load_dotenv
from sqlalchemy import create_engine, event, make_url
from sqlalchemy.orm import declarative_base, sessionmaker

load_dotenv()

DATABASE_URL = os.getenv("DATABASE_URL", "").strip()

if not DATABASE_URL:
    raise ValueError("DATABASE_URL is not set in the .env file")

def connection_options(url):
    if url.get_backend_name() != "postgresql":
        return {}
    args = {"connect_timeout": 15}
    host = url.host or ""
    if host.endswith(".neon.tech"):
        import certifi
        args.update(sslmode="verify-full", sslrootcert=certifi.where())
    elif os.getenv("VERCEL") or host.endswith((".supabase.co", ".supabase.com")):
        if url.query.get("sslmode") not in ("verify-ca", "verify-full"):
            args["sslmode"] = "require"
    options = {"connect_args": args}
    if os.getenv("VERCEL"):
        # The provider pools connections across serverless workers.
        from sqlalchemy.pool import NullPool
        options["poolclass"] = NullPool
    return options


engine = create_engine(
    DATABASE_URL, pool_pre_ping=True, hide_parameters=True,
    **connection_options(make_url(DATABASE_URL)),
)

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
