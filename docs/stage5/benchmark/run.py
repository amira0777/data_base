"""Замер четырёх операций в новой отдельной БД с помощью PostgreSQL 17."""

import re
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent


def run(*args: str) -> None:
    """Остановить сценарий при первой ошибке любого инструмента."""
    subprocess.run(args, cwd=HERE, check=True)


def main() -> None:
    if len(sys.argv) != 2 or not re.fullmatch(r"hotel_bench_[a-z0-9_]{1,40}", sys.argv[1]):
        raise SystemExit("Пример запуска — python run.py hotel_bench_01")
    name = sys.argv[1]
    # Если имя уже занято, createdb вернёт ошибку до выполнения SQL.
    run("createdb", "--template=template0", "--encoding=UTF8", name)
    psql = ("psql", "-X", "-v", "ON_ERROR_STOP=1", "-d", name)
    run(*psql, "-f", "load.sql", "-f", "measure.sql")
    for op in range(1, 5):
        for warmup, calls in ((1, 5), (0, 40)):
            run(
                "pgbench", "-n", "-c", "10", "-j", "2", "-t", str(calls),
                "-D", f"op={op}", "-D", f"warmup={warmup}", "--random-seed=42",
                "-f", "sample.pgbench", name,
            )
    run(*psql, "-f", "results.sql")


if __name__ == "__main__":
    main()
