# Проверка ограничений PostgreSQL

[Скрипт](sql/04_checks.sql) · [Протокол сервера](results/checks.txt) · [К реализации](stage5_implementation.md)

Каждая команда выполняется внутри вложенной транзакции. Проверка сверяет код SQLSTATE и имя ограничения. Для обязательного поля проверяется код ошибки. Отсутствие ожидаемого отказа прерывает тест. Тестовые изменения откатываются.

| № | Правило | Проверяемый случай | Команда | SQLSTATE и ограничение |
| ---: | :--- | :--- | :--- | :--- |
| 1 | Б1 | Повтор ключа корпуса | `INSERT INTO building (building_id,name) OVERRIDING SYSTEM VALUE VALUES (1,'Новый')` | `23505` · `pk_building` |
| 2 | Б1 | Этаж без корпуса | `INSERT INTO floor (floor_id,building_id,floor_no) OVERRIDING SYSTEM VALUE VALUES (-1,9999,1)` | `23503` · `fk_floor_building` |
| 3 | Б1 | Повтор названия корпуса | `UPDATE building SET name='Северный' WHERE building_id=2` | `23505` · `uq_building` |
| 4 | Б1 | Повтор номера этажа | `UPDATE floor SET floor_no=1 WHERE floor_id=2` | `23505` · `uq_floor` |
| 5 | Б1 | Две комнаты 101 на одном этаже | `UPDATE room SET room_no='101' WHERE room_id=2` | `23505` · `uq_room` |
| 6 | Б1 | Повтор документа | `UPDATE guest SET document_no='DEMO-G-001' WHERE guest_id=2` | `23505` · `uq_guest` |
| 7 | Б1 | Повтор табельного номера | `UPDATE employee SET staff_no='EMP-001' WHERE employee_id=2` | `23505` · `uq_employee` |
| 8 | Б1 | Дубль категории | `UPDATE room_category SET name='Стандарт' WHERE category_id=2` | `23505` · `uq_room_category` |
| 9 | Б1 | Дубль услуги | `UPDATE service SET name='Завтрак' WHERE service_id=2` | `23505` · `uq_service` |
| 10 | Б1 | Дубль вида уборки | `UPDATE cleaning_type SET name='После выезда' WHERE type_id=2` | `23505` · `uq_cleaning_type` |
| 11 | Б1 | Удаление корпуса с этажами | `DELETE FROM building WHERE building_id=1` | `23503` · `fk_floor_building` |
| 12 | Б2 | Нулевой номер строки | `INSERT INTO booking_item VALUES (24,0,5,'2026-07-15','2026-07-17',2,4600,NULL)` | `23514` · `ck_booking_item_line_no` |
| 13 | Б2 | Ноль ночей | `INSERT INTO booking_item VALUES (24,1,5,'2026-07-15','2026-07-15',2,4600,NULL)` | `23514` · `ck_booking_item_dates` |
| 14 | Б2 | Выезд раньше заезда | `INSERT INTO booking_item VALUES (24,1,5,'2026-07-15','2026-07-14',2,4600,NULL)` | `23514` · `ck_booking_item_dates` |
| 15 | Б2 | Повторная продажа ночи | `INSERT INTO booking_item VALUES (24,1,1,'2026-07-15','2026-07-16',2,4600,NULL)` | `23P01` · `ex_booking_item_room_dates` |
| 16 | Б2 | Возврат отменённой строки после перепродажи | `UPDATE booking_item SET cancelled_at=NULL WHERE booking_id=4 AND line_no=1` | `23P01` · `ex_booking_item_room_dates` |
| 17 | Б2 | Отмена после заселения | `UPDATE booking_item SET cancelled_at=now() WHERE booking_id=1 AND line_no=1` | `23514` · `item_has_stay` |
| 18 | Б3 | Ноль мест в номере | `UPDATE room SET capacity=0 WHERE room_id=6` | `23514` · `ck_room_capacity` |
| 19 | Б3 | Ноль гостей | `INSERT INTO booking_item VALUES (24,1,5,'2026-07-15','2026-07-17',0,4600,NULL)` | `23514` · `ck_booking_item_guests` |
| 20 | Б3 | Три гостя при двух местах | `INSERT INTO booking_item VALUES (24,1,5,'2026-07-15','2026-07-16',3,4600,NULL)` | `23514` · `item_capacity` |
| 21 | Б3 | Бронь в ремонте | `INSERT INTO booking_item VALUES (24,1,8,'2026-07-15','2026-07-17',1,4600,NULL)` | `23514` · `item_repair` |
| 22 | Б4 | Выезд до заезда | `INSERT INTO stay OVERRIDING SYSTEM VALUE VALUES (-1,19,1,1,'2026-07-15 14:00','2026-07-15 13:00')` | `23514` · `ck_stay_times` |
| 23 | Б4 | Повторное заселение | `INSERT INTO stay OVERRIDING SYSTEM VALUE VALUES (-1,1,1,1,'2026-07-15 15:00',NULL)` | `23505` · `uq_stay` |
| 24 | Б4 | Заселение при уборке | `INSERT INTO stay OVERRIDING SYSTEM VALUE VALUES (-1,21,1,1,'2026-07-18 15:00',NULL)` | `23514` · `stay_not_ready` |
| 25 | Б4 | Заселение по отменённой строке | `INSERT INTO stay OVERRIDING SYSTEM VALUE VALUES (-1,4,1,1,'2026-07-15 15:00',NULL)` | `23514` · `stay_not_ready` |
| 26 | Б4 | Заезд до срока | `INSERT INTO stay OVERRIDING SYSTEM VALUE VALUES (-1,19,1,1,'2026-07-14 16:00',NULL)` | `23514` · `stay_outside_dates` |
| 27 | Б4 | Поздний выезд | `INSERT INTO stay OVERRIDING SYSTEM VALUE VALUES (-1,19,1,1,'2026-07-15 16:00','2026-07-21 11:00')` | `23514` · `stay_outside_dates` |
| 28 | Б4 | Отмена выезда | `UPDATE stay SET checked_out=NULL WHERE stay_id=3` | `23514` · `stay_fixed` |
| 29 | Б4 | Нет ответственного за заезд | `UPDATE stay SET employee_id=NULL WHERE stay_id=1` | `23502` · NOT NULL |
| 30 | Б4 | Выезд до принятого заказа | `UPDATE stay SET checked_out='2026-07-15 10:00' WHERE stay_id=1` | `23514` · `stay_has_later_order` |
| 31 | Б5 | Нулевой базовый тариф | `UPDATE room SET base_rate=0 WHERE room_id=5` | `23514` · `ck_room_base_rate` |
| 32 | Б5 | Нулевая ставка ночи | `INSERT INTO booking_item VALUES (24,1,5,'2026-07-15','2026-07-17',2,0,NULL)` | `23514` · `ck_booking_item_nightly_rate` |
| 33 | Б5 | Отрицательная цена в каталоге | `UPDATE service SET price=-1 WHERE service_id=1` | `23514` · `ck_service_price` |
| 34 | Б5 | Отрицательная цена в заказе | `UPDATE service_order SET unit_price=-1 WHERE order_id=1` | `23514` · `ck_service_order_unit_price` |
| 35 | Б5 | Нулевое количество | `UPDATE service_order SET quantity=0 WHERE order_id=1` | `23514` · `ck_service_order_quantity` |
| 36 | Б5 | Неизвестный статус заказа | `UPDATE service_order SET status='new' WHERE order_id=1` | `23514` · `ck_service_order_status` |
| 37 | Б5 | Заказ до заезда | `UPDATE service_order SET ordered_at='2026-07-12 12:00' WHERE order_id=1` | `23514` · `order_outside_stay` |
| 38 | Б6 | Нулевая сумма | `UPDATE payment SET amount=0 WHERE payment_id=1` | `23514` · `ck_payment_amount` |
| 39 | Б6 | Сумма NaN | `UPDATE payment SET amount='NaN' WHERE payment_id=1` | `23514` · `ck_payment_amount` |
| 40 | Б6 | Неизвестный способ оплаты | `UPDATE payment SET method='other' WHERE payment_id=1` | `23514` · `ck_payment_method` |
| 41 | Б6 | Неизвестный статус платежа | `UPDATE payment SET status='new' WHERE payment_id=1` | `23514` · `ck_payment_status` |
| 42 | Б7 | Занятость вместо технического состояния | `UPDATE room SET condition='booked' WHERE room_id=5` | `23514` · `ck_room_condition` |
| 43 | Б7 | Нулевой норматив уборки | `UPDATE cleaning_type SET minutes=0 WHERE type_id=1` | `23514` · `ck_cleaning_type_minutes` |
| 44 | Б7 | Завершение уборки до начала | `UPDATE cleaning_assignment SET finished_at=scheduled_at-interval '1 minute' WHERE room_id=7` | `23514` · `ck_cleaning_assignment_times` |
| 45 | Б7 | Повторное назначение на ту же дату и время | `INSERT INTO cleaning_assignment SELECT * FROM cleaning_assignment WHERE room_id=7` | `23505` · `pk_cleaning_assignment` |
| 46 | Б3 | Сокращение вместимости после брони | `UPDATE room SET capacity=1 WHERE room_id=5` | `23514` · `room_has_guests` |
| 47 | Б3 | Ремонт при действующей брони | `UPDATE room SET condition='repair' WHERE room_id=5` | `23514` · `room_has_guests` |
| 48 | Б2 | Пересечение в одной брони | `INSERT INTO booking_item VALUES(24,92,5,CURRENT_DATE+300,CURRENT_DATE+302,2,4600,NULL)` | `23P01` · `ex_booking_item_room_dates` |
| 49 | Б4 | Въезд в неосвобождённую комнату | `INSERT INTO stay OVERRIDING SYSTEM VALUE VALUES (-3,24,91,1,CURRENT_DATE+302+time '14:00',NULL)` | `23514` · `stay_collision` |
