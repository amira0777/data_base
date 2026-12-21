"""Локальная панель администратора гостиницы. Только чтение из схемы hotel."""

import json
import re
from datetime import date
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlsplit

import psycopg
from psycopg.rows import dict_row

ROOT = Path(__file__).resolve().parent
HOST, PORT = "127.0.0.1", 8080
FILES = {
    "/": ("index.html", "text/html"),
    "/app.js": ("app.js", "text/javascript"),
    "/style.css": ("style.css", "text/css"),
}


def read_data(resource: str, value: str) -> dict:
    """Читаем итоги и строки счёта в одном снимке данных."""
    if resource == "/api/rooms":
        if not re.fullmatch(r"[0-9]{4}-[0-9]{2}-[0-9]{2}", value):
            raise ValueError
        day = date.fromisoformat(value)
    else:
        if not re.fullmatch(r"[1-9][0-9]{0,18}", value) or int(value) >= 2**63:
            raise ValueError
        booking = int(value)

    with psycopg.connect(connect_timeout=4, row_factory=dict_row) as db:
        db.read_only = True
        db.isolation_level = psycopg.IsolationLevel.REPEATABLE_READ
        db.execute("SET LOCAL statement_timeout = '5s'")
        if resource == "/api/rooms":
            rows = db.execute(
                """
                SELECT b.building_id, b.name AS building_name, r.floor_no, r.room_id,
                       r.room_no, r.category, r.capacity, r.base_rate,
                       r.condition, r.reserved, r.bookable
                FROM hotel.building AS b
                LEFT JOIN hotel.rooms_on(%s::date) AS r USING (building_id)
                ORDER BY b.building_id, r.floor_no, r.room_no
                """,
                (day,),
            ).fetchall()
            return {"rooms": rows}

        bill = db.execute(
            """
            SELECT booking_id::text, room_total, service_total, total, paid, balance
            FROM hotel.v_booking_bill WHERE booking_id = %s
            """,
            (booking,),
        ).fetchone()
        if bill is None:
            raise LookupError
        orders = db.execute(
            """
            SELECT sv.name, st.line_no, so.quantity, so.unit_price,
                   so.quantity * so.unit_price AS amount
            FROM hotel.stay AS st
            JOIN hotel.service_order AS so USING (stay_id)
            JOIN hotel.service AS sv USING (service_id)
            WHERE st.booking_id = %s AND so.status = 'done'
            ORDER BY st.line_no, so.ordered_at, so.order_id
            """,
            (booking,),
        ).fetchall()
        return {"bill": bill, "orders": orders}


class Handler(BaseHTTPRequestHandler):
    """Отдаёт только три файла панели и два параметризованных отчёта."""

    def send_body(self, body: bytes, kind: str, status: int = 200) -> None:
        self.send_response(status)
        self.send_header("Content-Type", kind + "; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header(
            "Content-Security-Policy",
            "default-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'self'",
        )
        self.end_headers()
        self.wfile.write(body)

    def send_json(self, result: dict, status: int = 200) -> None:
        # Decimal передаётся строкой, расчёты выполняются в PostgreSQL.
        payload = json.dumps(result, default=str, ensure_ascii=False).encode()
        self.send_body(payload, "application/json", status)

    def do_GET(self) -> None:
        if self.headers.get("Host") not in {f"{HOST}:{PORT}", f"localhost:{PORT}"}:
            self.send_error(HTTPStatus.FORBIDDEN)
            return
        url = urlsplit(self.path)
        if url.path == "/favicon.ico":
            self.send_body(b"", "image/x-icon", 204)
            return
        if url.path in FILES:
            name, kind = FILES[url.path]
            self.send_body((ROOT / name).read_bytes(), kind)
            return
        key = {"/api/rooms": "date", "/api/bill": "id"}.get(url.path)
        if not key:
            self.send_error(HTTPStatus.NOT_FOUND)
            return
        try:
            values = parse_qs(url.query, strict_parsing=True, max_num_fields=1)
            if set(values) != {key}:
                raise ValueError
            self.send_json(read_data(url.path, values[key][0]))
        except ValueError:
            self.send_json({"error": "Проверьте дату или номер брони."}, 400)
        except LookupError:
            self.send_json({"error": "Брони с таким номером нет."}, 404)
        except psycopg.Error as error:
            self.log_error("PostgreSQL: %s (%s)", type(error).__name__, error.sqlstate)
            self.send_json({"error": "Проверьте подключение к базе и запуск SQL-скриптов."}, 503)


if __name__ == "__main__":
    with ThreadingHTTPServer((HOST, PORT), Handler) as server:
        print(f"Панель гостиницы доступна по адресу http://{HOST}:{PORT}/", flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
