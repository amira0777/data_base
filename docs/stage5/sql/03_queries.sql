-- Каталог запросов. Пример на 15 июля 2026 года, 18:00 по Москве.
BEGIN READ ONLY;
SET LOCAL search_path = hotel, public;
SET LOCAL TIME ZONE 'Europe/Moscow';

-- Q1 · Загрузка каждого корпуса. В знаменателе весь фонд, включая ремонт.
-- LEFT JOIN сохраняет корпуса без номеров. Для пустого фонда доля не определена.
SELECT b.name AS "Корпус", count(r.room_id) AS "Фонд",
       count(*) FILTER (WHERE r.reserved) AS "Бронь",
       count(*) FILTER (WHERE r.condition = 'repair') AS "Ремонт",
       count(*) FILTER (WHERE r.bookable) AS "Свободно",
       round(100.0 * count(*) FILTER (WHERE r.reserved) /
             nullif(count(r.room_id), 0), 2) AS "Загрузка, %"
FROM building b LEFT JOIN rooms_on(DATE '2026-07-15') r USING (building_id)
GROUP BY b.building_id, b.name ORDER BY b.building_id;

-- Q2 · Стоимость услуг и остаток по брони 1, включая обе комнаты.
-- Строка будет и у брони без услуг. Суммы в рублях.
SELECT booking_id AS "Бронь", room_total AS "Ночи", service_total AS "Услуги",
       total AS "Начислено", paid AS "Оплачено", balance AS "Остаток"
FROM v_booking_bill WHERE booking_id = 1;

-- Q3 · Какие номера можно забронировать на ночь с 15 на 16 июля?
-- Уборка допустима для брони, но перед заездом номер должен быть готов.
SELECT building_name AS "Корпус", floor_no AS "Этаж", room_no AS "Номер",
       category AS "Категория", capacity AS "Мест", base_rate AS "Тариф",
       CASE condition WHEN 'ready' THEN 'готов' ELSE 'уборка' END AS "Состояние"
FROM rooms_on(DATE '2026-07-15') WHERE bookable
ORDER BY building_id, floor_no, room_no;

-- Q4 · Из чего сложилась сумма за услуги? Нулевые строки объясняют расхождение с заказами.
SELECT s.line_no AS "Строка", v.name AS "Услуга", o.status AS "Статус",
       o.quantity AS "Кол-во", o.unit_price AS "Цена",
       CASE WHEN o.status = 'done' THEN o.quantity * o.unit_price ELSE 0 END AS "В счёт"
FROM stay s JOIN service_order o USING (stay_id) JOIN service v USING (service_id)
WHERE s.booking_id = 1 ORDER BY s.line_no, o.ordered_at, o.order_id;

-- Q5 · Комната на весь период с 15 по 18 июля для двоих. Ищем стандарт.
WITH request AS (
    SELECT daterange('2026-07-15', '2026-07-18', '[)') AS dates, 2 AS guests
)
SELECT b.name AS "Корпус", f.floor_no AS "Этаж", r.room_no AS "Номер",
       r.capacity AS "Мест", r.base_rate AS "Цена ночи"
FROM room r JOIN floor f USING (floor_id) JOIN building b USING (building_id)
JOIN room_category c USING (category_id) CROSS JOIN request q
WHERE r.condition <> 'repair' AND c.name = 'Стандарт' AND r.capacity >= q.guests
  AND NOT EXISTS (
      SELECT FROM booking_item i WHERE i.room_id = r.room_id AND i.cancelled_at IS NULL
      AND daterange(i.arrival, i.departure, '[)') && q.dates
  )
ORDER BY r.base_rate, b.name, f.floor_no, r.room_no;

-- Q6 · Пять услуг с наибольшей выручкой среди выполненных не менее двух раз.
SELECT v.name AS "Услуга", count(*) AS "Заказов", sum(o.quantity) AS "Единиц",
       sum(o.quantity * o.unit_price) AS "Выручка",
       round(avg(o.quantity * o.unit_price), 2) AS "Средний заказ"
FROM service_order o JOIN service v USING (service_id)
WHERE o.status = 'done' GROUP BY v.service_id, v.name HAVING count(*) >= 2
ORDER BY "Выручка" DESC, v.name LIMIT 5;

-- Q7 · Брони конкретного гостя, включая будущие и ещё не оплаченные.
SELECT b.booking_id AS "Бронь", b.created_at AS "Создана",
       v.total AS "Начислено", v.paid AS "Оплаты", v.balance AS "Остаток"
FROM booking b JOIN guest g USING (guest_id) JOIN v_booking_bill v USING (booking_id)
WHERE g.document_no = 'DEMO-G-001' ORDER BY b.created_at DESC, b.booking_id;

-- Q8 · План стойки на день. UNION ALL сохраняет оба события при смене гостей.
WITH agenda AS (
    SELECT booking_id, line_no, room_id, arrival AS day, 'Заезд' AS event
    FROM booking_item WHERE cancelled_at IS NULL
    UNION ALL
    SELECT booking_id, line_no, room_id, departure, 'Выезд'
    FROM booking_item WHERE cancelled_at IS NULL
)
SELECT a.event AS "Событие", b.name AS "Корпус", f.floor_no AS "Этаж",
       r.room_no AS "Номер", a.booking_id AS "Бронь", a.line_no AS "Строка"
FROM agenda a JOIN room r USING (room_id)
JOIN floor f USING (floor_id) JOIN building b USING (building_id)
WHERE a.day = DATE '2026-07-15'
ORDER BY b.building_id, f.floor_no, r.room_no, a.event, a.booking_id;

-- Q9 · Очередь незавершённых уборок и норматив по каждой работе.
SELECT a.scheduled_at AS "Начало", b.name AS "Корпус", f.floor_no AS "Этаж",
       r.room_no AS "Номер", e.staff_no AS "Сотрудник", t.name AS "Уборка", t.minutes AS "Минут"
FROM cleaning_assignment a JOIN employee e USING (employee_id)
JOIN cleaning_type t USING (type_id) JOIN room r USING (room_id)
JOIN floor f USING (floor_id) JOIN building b USING (building_id)
WHERE a.finished_at IS NULL ORDER BY a.scheduled_at, a.room_id;

-- Q10 · Контроль конфликтов. Один конфликт вернулся бы один раз. Ожидается пустой набор.
SELECT a.room_id, a.booking_id AS booking_a, a.line_no AS line_a,
       b.booking_id AS booking_b, b.line_no AS line_b
FROM booking_item a JOIN booking_item b
  ON a.room_id = b.room_id AND (a.booking_id,a.line_no) < (b.booking_id,b.line_no)
 AND daterange(a.arrival,a.departure,'[)') && daterange(b.arrival,b.departure,'[)')
WHERE a.cancelled_at IS NULL AND b.cancelled_at IS NULL
ORDER BY a.room_id, booking_a, line_a, booking_b, line_b;
COMMIT;
