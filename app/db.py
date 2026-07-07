import os
from pathlib import Path

import pymysql
from pymysql.cursors import DictCursor


def load_env_file():
    env_path = Path(__file__).resolve().parents[1] / ".env"
    if not env_path.exists():
        return
    for line in env_path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        os.environ.setdefault(key.strip(), value.strip())


def get_connection():
    load_env_file()
    return pymysql.connect(
        host=os.getenv("DB_HOST", "127.0.0.1"),
        port=int(os.getenv("DB_PORT", "3306")),
        user=os.getenv("DB_USER", "root"),
        password=os.getenv("DB_PASSWORD", "123456"),
        database=os.getenv("DB_NAME", "island_powerbank"),
        charset="utf8mb4",
        cursorclass=DictCursor,
        autocommit=False,
    )


def fetch_all(sql, args=None):
    with get_connection() as conn:
        with conn.cursor() as cursor:
            cursor.execute(sql, args or ())
            return cursor.fetchall()


def fetch_one(sql, args=None):
    rows = fetch_all(sql, args)
    return rows[0] if rows else None


def execute(sql, args=None):
    with get_connection() as conn:
        try:
            with conn.cursor() as cursor:
                cursor.execute(sql, args or ())
                last_id = cursor.lastrowid
            conn.commit()
            return last_id
        except Exception:
            conn.rollback()
            raise
