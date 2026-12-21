# Как изменится счёт после подачи ужина

В [тестовом наборе](../../docs/stage5/sql/02_seed.sql) у брони № 1 есть заказ двух ужинов по 1 300 ₽. Пока заказ ожидает выполнения, он не включается в счёт. Задача — проверить изменение задолженности на 2 600 ₽ и вернуть данные в исходное состояние.

## 1. Подготовить учебную базу

Запустите команды из корня репозитория в терминале с доступом к серверу PostgreSQL. Нужны права на создание базы и установку расширения `btree_gist`. Команды рассчитаны на новую базу `hotel_practice`. Если она уже заполнена этими скриптами, выполните только последнюю команду подключения.

```bash
createdb hotel_practice
psql -X -v ON_ERROR_STOP=1 -d hotel_practice -f docs/stage5/sql/01_schema.sql
psql -X -v ON_ERROR_STOP=1 -d hotel_practice -f docs/stage5/sql/02_seed.sql
psql -X -d hotel_practice
```

[Первый скрипт](../../docs/stage5/sql/01_schema.sql) создаёт объекты в схеме `hotel`. Во втором скрипте справочники загружаются раньше зависимых строк. Начиная со следующего шага, вводите команды в одном сеансе `psql`.

## 2. Найти заказ

```sql
SELECT current_database(), count(*) AS base_tables
FROM information_schema.tables
WHERE table_schema = 'hotel' AND table_type = 'BASE TABLE';

SELECT s.booking_id, o.order_id, v.name, o.quantity,
       o.unit_price, o.status, o.quantity * o.unit_price AS amount
FROM hotel.service_order AS o
JOIN hotel.stay AS s USING (stay_id)
JOIN hotel.service AS v USING (service_id)
WHERE s.booking_id = 1 AND o.status = 'pending';
```

Первый запрос показывает 14 таблиц. Второй возвращает одну строку.

| Бронь | Заказ | Услуга | Количество | Цена, ₽ | Состояние | Сумма, ₽ |
| ---: | ---: | :--- | ---: | ---: | :--- | ---: |
| 1 | 3 | Ужин | 2 | 1 300 | pending | 2 600 |

## 3. Изменить заказ внутри транзакции

Выполните блок целиком. Сначала он показывает исходный счёт и блокирует выбранный заказ на время проверки. Условие `status = 'pending'` не позволит повторно обработать уже выполненный заказ.

```sql
BEGIN;

SELECT order_id, stay_id, status, employee_id
FROM hotel.service_order
WHERE order_id = 3 AND stay_id = 1
FOR UPDATE;

SELECT service_total, total, paid, balance
FROM hotel.v_booking_bill WHERE booking_id = 1;

UPDATE hotel.service_order
SET status = 'done', employee_id = 5
WHERE order_id = 3 AND stay_id = 1 AND status = 'pending'
RETURNING order_id, status, employee_id;

SELECT service_total, total, paid, balance
FROM hotel.v_booking_bill WHERE booking_id = 1;

ROLLBACK;

SELECT service_total, total, paid, balance
FROM hotel.v_booking_bill WHERE booking_id = 1;

SELECT order_id, status, employee_id
FROM hotel.service_order WHERE order_id = 3;
```

## 4. Сверить результаты

| Состояние брони № 1 | Услуги, ₽ | Всего, ₽ | Оплачено, ₽ | Остаток, ₽ |
| :--- | ---: | ---: | ---: | ---: |
| До изменения | 4 500 | 28 400 | 20 000 | 8 400 |
| После подачи ужина | 7 100 | 31 000 | 20 000 | 11 000 |
| После `ROLLBACK` | 4 500 | 28 400 | 20 000 | 8 400 |

Обновление заказа не создаёт платёж. Начисления и задолженность выросли на одну сумму, а сумма оплаты осталась прежней. После отката у заказа № 3 снова установлено состояние `pending`, поле исполнителя пустое (`NULL`). Если блок пришлось прервать после `BEGIN`, завершите транзакцию командой `ROLLBACK;`.

[Проверки ограничений и результаты запросов на этапе 5](../../docs/stage5/stage5_implementation.md) · [К разделу](README.md)
