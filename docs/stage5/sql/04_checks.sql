-- Регрессионные проверки на демоданных. Внешняя транзакция откатывается.
-- Явные отрицательные id не расходуют последовательности.
BEGIN;
SET LOCAL search_path = hotel, public;
SET LOCAL TIME ZONE 'Europe/Moscow';

SELECT * FROM v_booking_bill WHERE booking_id IN (1, 2, 4, 24) ORDER BY booking_id;
SELECT room_id, capacity, condition FROM room WHERE room_id = 5;
SELECT booking_id, line_no, arrival, departure, cancelled_at
FROM booking_item WHERE room_id = 3 ORDER BY arrival, booking_id;

-- Две соседние позиции допустимы даже в одной брони.
INSERT INTO booking_item VALUES
    (24,90,5,CURRENT_DATE+300,CURRENT_DATE+302,2,4600,NULL),
    (24,91,5,CURRENT_DATE+302,CURRENT_DATE+304,2,4600,NULL);
INSERT INTO stay (stay_id,booking_id,line_no,employee_id,checked_in)
OVERRIDING SYSTEM VALUE VALUES (-2,24,90,1,CURRENT_DATE+300+time '14:00');

CREATE TEMP TABLE failures_to_try (
    id int PRIMARY KEY, rule text, scenario text, expected text, object_name text, command text
) ON COMMIT DROP;
INSERT INTO failures_to_try VALUES
    (1,'Б1','Повтор ключа корпуса','23505','pk_building',
     $sql$INSERT INTO building (building_id,name) OVERRIDING SYSTEM VALUE VALUES (1,'Новый')$sql$),
    (2,'Б1','Этаж без корпуса','23503','fk_floor_building',
     $sql$INSERT INTO floor (floor_id,building_id,floor_no) OVERRIDING SYSTEM VALUE VALUES (-1,9999,1)$sql$),
    (3,'Б1','Повтор названия корпуса','23505','uq_building',
     $sql$UPDATE building SET name='Северный' WHERE building_id=2$sql$),
    (4,'Б1','Повтор номера этажа','23505','uq_floor',
     $sql$UPDATE floor SET floor_no=1 WHERE floor_id=2$sql$),
    (5,'Б1','Две комнаты 101 на одном этаже','23505','uq_room',
     $sql$UPDATE room SET room_no='101' WHERE room_id=2$sql$),
    (6,'Б1','Повтор документа','23505','uq_guest',
     $sql$UPDATE guest SET document_no='DEMO-G-001' WHERE guest_id=2$sql$),
    (7,'Б1','Повтор табельного номера','23505','uq_employee',
     $sql$UPDATE employee SET staff_no='EMP-001' WHERE employee_id=2$sql$),
    (8,'Б1','Дубль категории','23505','uq_room_category',
     $sql$UPDATE room_category SET name='Стандарт' WHERE category_id=2$sql$),
    (9,'Б1','Дубль услуги','23505','uq_service',
     $sql$UPDATE service SET name='Завтрак' WHERE service_id=2$sql$),
    (10,'Б1','Дубль вида уборки','23505','uq_cleaning_type',
     $sql$UPDATE cleaning_type SET name='После выезда' WHERE type_id=2$sql$),
    (11,'Б1','Удаление корпуса с этажами','23503','fk_floor_building',
     $sql$DELETE FROM building WHERE building_id=1$sql$),
    (12,'Б2','Нулевой номер строки','23514','ck_booking_item_line_no',
     $sql$INSERT INTO booking_item VALUES (24,0,5,'2026-07-15','2026-07-17',2,4600,NULL)$sql$),
    (13,'Б2','Ноль ночей','23514','ck_booking_item_dates',
     $sql$INSERT INTO booking_item VALUES (24,1,5,'2026-07-15','2026-07-15',2,4600,NULL)$sql$),
    (14,'Б2','Выезд раньше заезда','23514','ck_booking_item_dates',
     $sql$INSERT INTO booking_item VALUES (24,1,5,'2026-07-15','2026-07-14',2,4600,NULL)$sql$),
    (15,'Б2','Повторная продажа ночи','23P01','ex_booking_item_room_dates',
     $sql$INSERT INTO booking_item VALUES (24,1,1,'2026-07-15','2026-07-16',2,4600,NULL)$sql$),
    (16,'Б2','Возврат отменённой строки после перепродажи','23P01','ex_booking_item_room_dates',
     $sql$UPDATE booking_item SET cancelled_at=NULL WHERE booking_id=4 AND line_no=1$sql$),
    (17,'Б2','Отмена после заселения','23514','item_has_stay',
     $sql$UPDATE booking_item SET cancelled_at=now() WHERE booking_id=1 AND line_no=1$sql$),
    (18,'Б3','Ноль мест в номере','23514','ck_room_capacity',
     $sql$UPDATE room SET capacity=0 WHERE room_id=6$sql$),
    (19,'Б3','Ноль гостей','23514','ck_booking_item_guests',
     $sql$INSERT INTO booking_item VALUES (24,1,5,'2026-07-15','2026-07-17',0,4600,NULL)$sql$),
    (20,'Б3','Три гостя при двух местах','23514','item_capacity',
     $sql$INSERT INTO booking_item VALUES (24,1,5,'2026-07-15','2026-07-16',3,4600,NULL)$sql$),
    (21,'Б3','Бронь в ремонте','23514','item_repair',
     $sql$INSERT INTO booking_item VALUES (24,1,8,'2026-07-15','2026-07-17',1,4600,NULL)$sql$),
    (22,'Б4','Выезд до заезда','23514','ck_stay_times',
     $sql$INSERT INTO stay OVERRIDING SYSTEM VALUE VALUES (-1,19,1,1,'2026-07-15 14:00','2026-07-15 13:00')$sql$),
    (23,'Б4','Повторное заселение','23505','uq_stay',
     $sql$INSERT INTO stay OVERRIDING SYSTEM VALUE VALUES (-1,1,1,1,'2026-07-15 15:00',NULL)$sql$),
    (24,'Б4','Заселение при уборке','23514','stay_not_ready',
     $sql$INSERT INTO stay OVERRIDING SYSTEM VALUE VALUES (-1,21,1,1,'2026-07-18 15:00',NULL)$sql$),
    (25,'Б4','Заселение по отменённой строке','23514','stay_not_ready',
     $sql$INSERT INTO stay OVERRIDING SYSTEM VALUE VALUES (-1,4,1,1,'2026-07-15 15:00',NULL)$sql$),
    (26,'Б4','Заезд до срока','23514','stay_outside_dates',
     $sql$INSERT INTO stay OVERRIDING SYSTEM VALUE VALUES (-1,19,1,1,'2026-07-14 16:00',NULL)$sql$),
    (27,'Б4','Поздний выезд','23514','stay_outside_dates',
     $sql$INSERT INTO stay OVERRIDING SYSTEM VALUE VALUES (-1,19,1,1,'2026-07-15 16:00','2026-07-21 11:00')$sql$),
    (28,'Б4','Отмена выезда','23514','stay_fixed',
     $sql$UPDATE stay SET checked_out=NULL WHERE stay_id=3$sql$),
    (29,'Б4','Нет ответственного за заезд','23502','-',
     $sql$UPDATE stay SET employee_id=NULL WHERE stay_id=1$sql$),
    (30,'Б4','Выезд до принятого заказа','23514','stay_has_later_order',
     $sql$UPDATE stay SET checked_out='2026-07-15 10:00' WHERE stay_id=1$sql$),
    (31,'Б5','Нулевой базовый тариф','23514','ck_room_base_rate',
     $sql$UPDATE room SET base_rate=0 WHERE room_id=5$sql$),
    (32,'Б5','Нулевая ставка ночи','23514','ck_booking_item_nightly_rate',
     $sql$INSERT INTO booking_item VALUES (24,1,5,'2026-07-15','2026-07-17',2,0,NULL)$sql$),
    (33,'Б5','Отрицательная цена в каталоге','23514','ck_service_price',
     $sql$UPDATE service SET price=-1 WHERE service_id=1$sql$),
    (34,'Б5','Отрицательная цена в заказе','23514','ck_service_order_unit_price',
     $sql$UPDATE service_order SET unit_price=-1 WHERE order_id=1$sql$),
    (35,'Б5','Нулевое количество','23514','ck_service_order_quantity',
     $sql$UPDATE service_order SET quantity=0 WHERE order_id=1$sql$),
    (36,'Б5','Неизвестный статус заказа','23514','ck_service_order_status',
     $sql$UPDATE service_order SET status='new' WHERE order_id=1$sql$),
    (37,'Б5','Заказ до заезда','23514','order_outside_stay',
     $sql$UPDATE service_order SET ordered_at='2026-07-12 12:00' WHERE order_id=1$sql$),
    (38,'Б6','Нулевая сумма','23514','ck_payment_amount',
     $sql$UPDATE payment SET amount=0 WHERE payment_id=1$sql$),
    (39,'Б6','Сумма NaN','23514','ck_payment_amount',
     $sql$UPDATE payment SET amount='NaN' WHERE payment_id=1$sql$),
    (40,'Б6','Неизвестный способ оплаты','23514','ck_payment_method',
     $sql$UPDATE payment SET method='other' WHERE payment_id=1$sql$),
    (41,'Б6','Неизвестный статус платежа','23514','ck_payment_status',
     $sql$UPDATE payment SET status='new' WHERE payment_id=1$sql$),
    (42,'Б7','Занятость вместо технического состояния','23514','ck_room_condition',
     $sql$UPDATE room SET condition='booked' WHERE room_id=5$sql$),
    (43,'Б7','Нулевой норматив уборки','23514','ck_cleaning_type_minutes',
     $sql$UPDATE cleaning_type SET minutes=0 WHERE type_id=1$sql$),
    (44,'Б7','Завершение уборки до начала','23514','ck_cleaning_assignment_times',
     $sql$UPDATE cleaning_assignment SET finished_at=scheduled_at-interval '1 minute' WHERE room_id=7$sql$),
    (45,'Б7','Повторное назначение на ту же дату и время','23505','pk_cleaning_assignment',
     $sql$INSERT INTO cleaning_assignment SELECT * FROM cleaning_assignment WHERE room_id=7$sql$),
    (46,'Б3','Сокращение вместимости после брони','23514','room_has_guests',
     $sql$UPDATE room SET capacity=1 WHERE room_id=5$sql$),
    (47,'Б3','Ремонт при действующей брони','23514','room_has_guests',
     $sql$UPDATE room SET condition='repair' WHERE room_id=5$sql$),
    (48,'Б2','Пересечение в одной брони','23P01','ex_booking_item_room_dates',
     $sql$INSERT INTO booking_item VALUES(24,92,5,CURRENT_DATE+300,CURRENT_DATE+302,2,4600,NULL)$sql$),
    (49,'Б4','Въезд в неосвобождённую комнату','23514','stay_collision',
     $sql$INSERT INTO stay OVERRIDING SYSTEM VALUE VALUES (-3,24,91,1,CURRENT_DATE+302+time '14:00',NULL)$sql$);

-- Имена всех CHECK должны встречаться в наборе испытаний.
DO $$
DECLARE
    t record;
    code text;
    cname text;
    msg text;
BEGIN
    IF EXISTS (
        SELECT conname FROM pg_constraint
        WHERE connamespace='hotel'::regnamespace AND contype='c'
        EXCEPT SELECT object_name FROM failures_to_try
    ) THEN
        RAISE EXCEPTION 'Есть непроверенные CHECK';
    END IF;
    FOR t IN SELECT * FROM failures_to_try ORDER BY id LOOP
        BEGIN
            EXECUTE t.command;
            RAISE EXCEPTION 'Тест % не вызвал ошибку', t.id;
        EXCEPTION WHEN integrity_constraint_violation THEN
            GET STACKED DIAGNOSTICS code = RETURNED_SQLSTATE,
                cname = CONSTRAINT_NAME, msg = MESSAGE_TEXT;
            IF code <> t.expected OR (t.object_name <> '-' AND cname IS DISTINCT FROM t.object_name) THEN
                RAISE EXCEPTION 'Тест % ожидал % %, получено % % (%)',
                      t.id, t.expected, t.object_name, code, cname, msg;
            END IF;
            RAISE NOTICE 'OK % · % · % · % % · %', t.id, t.rule, t.scenario, code, cname, msg;
        END;
    END LOOP;
END $$;

-- Новый гость может заехать после фактического выезда предыдущего в ту же дату.
SELECT stay_id, checked_in, checked_out FROM stay WHERE stay_id=-2;
UPDATE stay SET checked_out = CURRENT_DATE+302+time '11:00' WHERE stay_id=-2;
INSERT INTO stay (stay_id,booking_id,line_no,employee_id,checked_in)
OVERRIDING SYSTEM VALUE VALUES (-3,24,91,1,CURRENT_DATE+302+time '14:00');

-- Повышение цены в справочнике не меняет уже принятый заказ.
SELECT service_id, price FROM service WHERE service_id=1;
UPDATE service SET price=1500 WHERE service_id=1;
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM v_booking_bill WHERE booking_id=1 AND
        (room_total,service_total,total,paid,balance)=(23900,4500,28400,20000,8400))
        THEN RAISE EXCEPTION 'Ошибка расчёта или размножение строк'; END IF;
    IF NOT EXISTS (SELECT FROM v_booking_bill WHERE booking_id=2 AND service_total=0 AND balance=0)
        THEN RAISE EXCEPTION 'Потеряна бронь без услуг'; END IF;
    IF NOT EXISTS (SELECT FROM v_booking_bill WHERE booking_id=4 AND total=0)
        THEN RAISE EXCEPTION 'Начисление за отмену'; END IF;
    IF (SELECT count(*) FROM rooms_on('2026-07-15') WHERE bookable) <> 13
        OR (SELECT count(*) FROM rooms_on('2026-07-15') WHERE bookable AND condition='ready') <> 11
        OR (SELECT array_agg(n ORDER BY building_id) FROM
               (SELECT building_id,count(*) FILTER (WHERE reserved) n
                FROM rooms_on('2026-07-15') GROUP BY building_id) x) IS DISTINCT FROM ARRAY[4,5,0]::bigint[]
        THEN RAISE EXCEPTION 'Неверная выборка по корпусам'; END IF;
    RAISE NOTICE 'OK · Счёт, отмена, нулевые услуги, свободные номера и загрузка по корпусам';
END $$;
SELECT rule AS "Правило", count(*) AS "Ожидаемых отказов" FROM failures_to_try GROUP BY rule ORDER BY rule;
ROLLBACK;

-- Контроль возврата к исходному состоянию.
SELECT booking_id, total, balance FROM hotel.v_booking_bill WHERE booking_id=24;
