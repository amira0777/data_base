-- Только для отдельной, новой базы. Создание схемы завершается ошибкой,
-- если hotel уже существует. Тестовые вставки выполняются одной транзакцией.
\set ON_ERROR_STOP on
\ir ../sql/01_schema.sql
BEGIN;
SET LOCAL search_path = hotel, public;
SET LOCAL TIME ZONE 'Europe/Moscow';

INSERT INTO building (name)
SELECT 'Корпус ' || n FROM generate_series(1, 3) AS n;
INSERT INTO floor (building_id, floor_no)
SELECT b, f FROM generate_series(1, 3) AS b, generate_series(1, 5) AS f ORDER BY b, f;
INSERT INTO room_category (name)
SELECT 'Категория ' || n FROM generate_series(1, 10) AS n;
INSERT INTO room (floor_id, category_id, room_no, capacity, base_rate)
SELECT 1 + n / 20, 1 + n % 10, (101 + n % 20 + 100 * (n / 20 % 5))::text,
       2 + n % 3, 3000 + 500 * (n % 10)
FROM generate_series(0, 299) AS n ORDER BY n;
INSERT INTO guest (last_name, first_name, phone, document_no)
SELECT 'Гость', 'Тест-' || n, '+0-' || n, 'TEST-' || n
FROM generate_series(1, 15000) AS n;
INSERT INTO employee (staff_no, last_name, first_name, job_title, phone, hired_on)
SELECT '№' || n, 'Сотрудник', 'Тест-' || n,
       CASE WHEN n <= 35 THEN 'Администратор' WHEN n <= 70 THEN 'Официант' ELSE 'Горничная' END,
       '+0-00-' || n, DATE '2024-01-01'
FROM generate_series(1, 100) AS n ORDER BY n;
INSERT INTO service (name, price)
SELECT 'Услуга ' || n, 200 + 50 * n FROM generate_series(1, 50) AS n ORDER BY n;
INSERT INTO cleaning_type (name, minutes)
SELECT 'Уборка ' || n, n * 15 FROM generate_series(1, 4) AS n;

-- Десять броней дают одиннадцать позиций. Две последние принадлежат одной брони.
-- Каждый из 92 интервалов длится три ночи, интервалы отделены нулём или одной ночью.
CREATE TEMP VIEW slots AS
SELECT n, n / 11 * 10 + least(10, n % 11 + 1) AS booking_no,
       1 + (n % 11) / 10 AS line_no, 1 + n % 300 AS room_id,
       DATE '2026-01-01' + ((n / 300) * 362 / 91) AS arrival,
       (n * 17 + n / 55) % 55 AS state
FROM generate_series(0, 27499) AS n;

INSERT INTO booking (guest_id, created_at)
SELECT 1 + (booking_no - 1) % 15000, arrival - 15 + TIME '12:00'
FROM slots WHERE line_no = 1 ORDER BY booking_no;

-- В каждом блоке из 55 позиций 40 с заездом, 4 без заезда и 11 отменённых.
INSERT INTO booking_item
    (booking_id, line_no, room_id, arrival, departure, guests, nightly_rate, cancelled_at)
SELECT booking_no, line_no, room_id, arrival, arrival + 3, 1 + n % 2, base_rate,
       CASE WHEN state >= 44 THEN arrival - 3 + TIME '10:00' END
FROM slots JOIN room USING (room_id) ORDER BY n;
ANALYZE booking_item;

-- Для массовой подготовки направляем проверку пересечений в триггере
-- к индексам. Эти параметры действуют только при заполнении стенда.
SET LOCAL jit = off;
SET LOCAL enable_hashjoin = off;
SET LOCAL enable_mergejoin = off;
SET LOCAL enable_seqscan = off;
INSERT INTO stay (booking_id, line_no, employee_id, checked_in, checked_out)
SELECT booking_no, line_no, 1 + n % 35, arrival + TIME '14:00', arrival + 3 + TIME '11:00'
FROM slots WHERE state < 40 ORDER BY n;
SET LOCAL enable_hashjoin = on;
SET LOCAL enable_mergejoin = on;
SET LOCAL enable_seqscan = on;
ANALYZE stay;

INSERT INTO service_order
    (stay_id, service_id, employee_id, ordered_at, quantity, unit_price, status)
SELECT s.stay_id, v.service_id, 36 + (s.stay_id + k) % 35,
       s.checked_in + k * INTERVAL '1 day', 1, v.price, 'done'
FROM stay s
CROSS JOIN LATERAL generate_series(1, (1 + s.stay_id % 2)::integer) AS k
JOIN service v ON v.service_id = 1 + (s.stay_id + k) % 50;

-- При двух заказах оплачиваем проживание и услуги отдельно.
WITH charges AS (
    SELECT stay_id, count(*) AS orders, sum(quantity * unit_price) AS extras
    FROM service_order GROUP BY stay_id
)
INSERT INTO payment (stay_id, paid_at, amount, method, status)
SELECT s.stay_id, s.checked_out - k * INTERVAL '10 minutes',
       CASE WHEN orders = 1 THEN nightly_rate * 3 + extras
            WHEN k = 1 THEN nightly_rate * 3 ELSE extras END, 'card', 'posted'
FROM stay s JOIN charges USING (stay_id)
JOIN booking_item USING (booking_id, line_no)
CROSS JOIN LATERAL generate_series(1, orders) AS k;

INSERT INTO cleaning_assignment (room_id, scheduled_at, type_id, employee_id, finished_at)
SELECT i.room_id, start_at, kind, 71 + (i.room_id - 1) % 30,
       start_at + kind * INTERVAL '15 minutes'
FROM stay s JOIN booking_item i USING (booking_id, line_no)
CROSS JOIN LATERAL (VALUES (s.checked_in + INTERVAL '1 day', 1),
                           (s.checked_out + INTERVAL '10 minutes', 3)) AS t(start_at, kind);
COMMIT;

ANALYZE hotel.building;
ANALYZE hotel.floor;
ANALYZE hotel.room_category;
ANALYZE hotel.room;
ANALYZE hotel.guest;
ANALYZE hotel.employee;
ANALYZE hotel.booking;
ANALYZE hotel.booking_item;
ANALYZE hotel.stay;
ANALYZE hotel.service;
ANALYZE hotel.service_order;
ANALYZE hotel.payment;
ANALYZE hotel.cleaning_type;
ANALYZE hotel.cleaning_assignment;
