"""Copy the FitFlow public schema to an empty Neon database, or compare it."""
import argparse
from io import BytesIO
import os
import sys

import certifi
from sqlalchemy import MetaData, create_engine, make_url
from sqlalchemy.exc import SQLAlchemyError
import psycopg2


TABLES = (
    "users", "health_records", "calorie_records", "workouts", "exercises",
    "workout_sets", "weight_logs", "water_logs", "notifications", "fitflow_journal",
)


def connect(key, suffix, ca):
    url = make_url(os.environ[key])
    if (url.get_backend_name() != "postgresql" or not (url.host or "").endswith(suffix)
            or "-pooler." in url.host):
        raise ValueError(f"Unexpected {key} host. Use a Supabase session or direct Neon URL.")
    return create_engine(url, hide_parameters=True, connect_args={
        "sslmode": "verify-full", "sslrootcert": ca, "connect_timeout": 20,
    })


def schema(db):
    return [
        db.exec_driver_sql(query).all() for query in (
            """SELECT tablename, rowsecurity FROM pg_tables
               WHERE schemaname='public' ORDER BY 1""",
            """SELECT table_name, column_name, udt_name, character_maximum_length,
                      is_nullable, column_default FROM information_schema.columns
               WHERE table_schema='public' ORDER BY table_name, ordinal_position""",
            """SELECT conrelid::regclass::text, conname, pg_get_constraintdef(oid)
               FROM pg_constraint WHERE connamespace='public'::regnamespace ORDER BY 1,2""",
            """SELECT indexdef FROM pg_indexes WHERE schemaname='public' ORDER BY 1""",
            """SELECT sequencename, data_type, increment_by, min_value, max_value, cycle
               FROM pg_sequences WHERE schemaname='public' ORDER BY 1""",
        )
    ]


def contents(cursor, name):
    order = "user_id, key COLLATE \"C\"" if name == "fitflow_journal" else "id"
    data = BytesIO()
    cursor.copy_expert(f"COPY (SELECT * FROM public.{name} ORDER BY {order}) TO STDOUT", data)
    data.seek(0)
    return data


def positions(db):
    return db.exec_driver_sql(" UNION ALL ".join(
        f"SELECT '{name}', last_value, is_called FROM public.{name}_id_seq"
        for name in TABLES if name != "fitflow_journal"
    ) + " ORDER BY 1").all()


def transfer(source, target, verify):
    source.exec_driver_sql("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ, READ ONLY")
    if verify:
        target.exec_driver_sql("SET TRANSACTION ISOLATION LEVEL REPEATABLE READ, READ ONLY")
    for db in (source, target):
        db.exec_driver_sql("""
            SET LOCAL search_path = public;
            SET LOCAL row_security = off;
            SET LOCAL DateStyle = 'ISO, YMD';
            SET LOCAL TIME ZONE 'UTC';
            SET LOCAL extra_float_digits = 3;
            SET LOCAL lock_timeout = '5s';
        """)
    original = schema(source)
    if original[0] != sorted((name, True) for name in TABLES):
        raise ValueError("Unexpected source tables or disabled row security")
    if not verify:
        if target.exec_driver_sql("SELECT 1 FROM pg_class WHERE relnamespace='public'::regnamespace LIMIT 1").first():
            raise ValueError("Neon public schema is not empty. Refusing to overwrite it.")
        # Preserve legacy columns, nullability and indexes absent from the ORM.
        metadata = MetaData()
        metadata.reflect(bind=source, only=TABLES)
        metadata.create_all(target, checkfirst=False)
        for name in TABLES:
            target.exec_driver_sql(f"ALTER TABLE public.{name} ENABLE ROW LEVEL SECURITY")
        target.exec_driver_sql("REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC")
        target.exec_driver_sql("REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM PUBLIC")
    if schema(target) != original:
        raise ValueError("Schema, indexes, constraints or row security differ")
    with source.connection.cursor() as src, target.connection.cursor() as dst:
        for name in TABLES:
            data = contents(src, name)
            if not verify:
                dst.copy_expert(f"COPY public.{name} FROM STDIN", data)
            if data.getbuffer() != contents(dst, name).getbuffer():
                raise ValueError(f"Data differs in {name}")
            print(name, data.getvalue().count(b"\n"), "rows verified")
    sequences = positions(source)
    if not verify:
        for name, value, called in sequences:
            # RESTART is transactional. A failed comparison rolls back the schema too.
            target.exec_driver_sql(f"ALTER SEQUENCE public.{name}_id_seq RESTART WITH {int(value)}")
            if called:
                target.exec_driver_sql(f"SELECT nextval('public.{name}_id_seq')")
    if positions(target) != sequences:
        raise ValueError("Sequence positions differ")
    print(len(sequences), "sequences verified")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--verify", action="store_true", help="compare only, without writing")
    args = parser.parse_args()
    src = connect("SOURCE_DATABASE_URL", ".pooler.supabase.com", os.environ["SUPABASE_CA_FILE"])
    dst = connect("NEON_DIRECT_URL", ".neon.tech", certifi.where())
    try:
        with src.begin() as source, dst.begin() as target:
            transfer(source, target, args.verify)
    except (SQLAlchemyError, psycopg2.Error) as exc:
        # COPY errors may contain personal data.
        error = getattr(exc, "orig", exc)
        print("Database operation failed", type(error).__name__, getattr(error, "pgcode", None),
              file=sys.stderr)
        sys.exit(1)
    print("Verification complete" if args.verify else "Transfer committed")
