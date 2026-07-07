from pathlib import Path

import pymysql

from app.db import load_env_file


def split_mysql_script(script):
    delimiter = ";"
    buffer = []
    statements = []
    for raw_line in script.splitlines():
        line = raw_line.strip()
        if line.upper().startswith("DELIMITER"):
            delimiter = line.split()[1]
            continue
        buffer.append(raw_line)
        if raw_line.rstrip().endswith(delimiter):
            statement = "\n".join(buffer).rstrip()
            statement = statement[: -len(delimiter)].strip()
            buffer = []
            if statement:
                statements.append(statement)
    return statements


def main():
    load_env_file()
    from os import getenv

    root = Path(__file__).resolve().parent
    script = (root / "sql" / "01_schema.sql").read_text(encoding="utf-8")
    connection = pymysql.connect(
        host=getenv("DB_HOST", "127.0.0.1"),
        port=int(getenv("DB_PORT", "3306")),
        user=getenv("DB_USER", "root"),
        password=getenv("DB_PASSWORD", "123456"),
        charset="utf8mb4",
        autocommit=True,
    )
    try:
        with connection.cursor() as cursor:
            for statement in split_mysql_script(script):
                cursor.execute(statement)
            cursor.execute("SELECT COUNT(*) FROM island_powerbank.powerbanks")
            count = cursor.fetchone()[0]
        print(f"数据库初始化完成，样例设备数：{count}")
    finally:
        connection.close()


if __name__ == "__main__":
    main()
