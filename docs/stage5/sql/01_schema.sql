-- Гостиничный комплекс · PostgreSQL 17 · Запуск в новой базе, от имени её владельца.
-- Существующие данные не удаляются. Повторный запуск остановится на занятом имени схемы.
BEGIN;
CREATE EXTENSION IF NOT EXISTS btree_gist WITH SCHEMA public;
CREATE SCHEMA hotel;
SET LOCAL search_path = hotel, public;
SET LOCAL TIME ZONE 'Europe/Moscow';

-- Корпус
CREATE TABLE building (
    building_id      integer GENERATED ALWAYS AS IDENTITY,
    name             varchar(60) NOT NULL,
    CONSTRAINT pk_building PRIMARY KEY (building_id),
    CONSTRAINT uq_building UNIQUE (name)
);

-- Этаж
CREATE TABLE floor (
    floor_id         integer GENERATED ALWAYS AS IDENTITY,
    building_id      integer NOT NULL,
    floor_no         smallint NOT NULL,
    CONSTRAINT pk_floor PRIMARY KEY (floor_id),
    CONSTRAINT uq_floor UNIQUE (building_id, floor_no),
    CONSTRAINT fk_floor_building FOREIGN KEY (building_id)
        REFERENCES building (building_id) ON UPDATE RESTRICT ON DELETE RESTRICT
);

-- Категория
CREATE TABLE room_category (
    category_id      integer GENERATED ALWAYS AS IDENTITY,
    name             varchar(60) NOT NULL,
    description      text,
    CONSTRAINT pk_room_category PRIMARY KEY (category_id),
    CONSTRAINT uq_room_category UNIQUE (name)
);

-- Номер
CREATE TABLE room (
    room_id          integer GENERATED ALWAYS AS IDENTITY,
    floor_id         integer NOT NULL,
    category_id      integer NOT NULL,
    room_no          varchar(12) NOT NULL,
    capacity         smallint NOT NULL,
    base_rate        numeric(12,2) NOT NULL,
    condition        varchar(16) NOT NULL DEFAULT 'ready',
    CONSTRAINT pk_room PRIMARY KEY (room_id),
    CONSTRAINT uq_room UNIQUE (floor_id, room_no),
    CONSTRAINT fk_room_floor FOREIGN KEY (floor_id)
        REFERENCES floor (floor_id) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT fk_room_room_category FOREIGN KEY (category_id)
        REFERENCES room_category (category_id) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT ck_room_capacity CHECK (capacity > 0),
    CONSTRAINT ck_room_base_rate CHECK (base_rate > 0 AND base_rate <> 'NaN'),
    CONSTRAINT ck_room_condition CHECK (condition IN ('ready', 'cleaning', 'repair'))
);

-- Гость
CREATE TABLE guest (
    guest_id         integer GENERATED ALWAYS AS IDENTITY,
    last_name        varchar(80) NOT NULL,
    first_name       varchar(80) NOT NULL,
    middle_name      varchar(80),
    phone            varchar(25) NOT NULL,
    email            varchar(254),
    document_no      varchar(80) NOT NULL,
    CONSTRAINT pk_guest PRIMARY KEY (guest_id),
    CONSTRAINT uq_guest UNIQUE (document_no)
);

-- Сотрудник
CREATE TABLE employee (
    employee_id      integer GENERATED ALWAYS AS IDENTITY,
    staff_no         varchar(16) NOT NULL,
    last_name        varchar(80) NOT NULL,
    first_name       varchar(80) NOT NULL,
    job_title        varchar(80) NOT NULL,
    phone            varchar(25) NOT NULL,
    hired_on         date NOT NULL,
    CONSTRAINT pk_employee PRIMARY KEY (employee_id),
    CONSTRAINT uq_employee UNIQUE (staff_no)
);

-- Бронь
CREATE TABLE booking (
    booking_id       bigint GENERATED ALWAYS AS IDENTITY,
    guest_id         integer NOT NULL,
    created_at       timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_booking PRIMARY KEY (booking_id),
    CONSTRAINT fk_booking_guest FOREIGN KEY (guest_id)
        REFERENCES guest (guest_id) ON UPDATE RESTRICT ON DELETE RESTRICT
);

-- Позиция брони
CREATE TABLE booking_item (
    booking_id       bigint,
    line_no          smallint,
    room_id          integer NOT NULL,
    arrival          date NOT NULL,
    departure        date NOT NULL,
    guests           smallint NOT NULL,
    nightly_rate     numeric(12,2) NOT NULL,
    cancelled_at     timestamptz,
    CONSTRAINT pk_booking_item PRIMARY KEY (booking_id, line_no),
    CONSTRAINT fk_booking_item_booking FOREIGN KEY (booking_id)
        REFERENCES booking (booking_id) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT fk_booking_item_room FOREIGN KEY (room_id)
        REFERENCES room (room_id) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT ck_booking_item_line_no CHECK (line_no > 0),
    CONSTRAINT ck_booking_item_dates CHECK (isfinite(arrival) AND isfinite(departure) AND departure > arrival),
    CONSTRAINT ck_booking_item_guests CHECK (guests > 0),
    CONSTRAINT ck_booking_item_nightly_rate CHECK (nightly_rate > 0 AND nightly_rate <> 'NaN'),
    -- Один и тот же номер нельзя продать на одну и ту же ночь дважды.
    CONSTRAINT ex_booking_item_room_dates EXCLUDE USING gist (
        room_id WITH =, daterange(arrival, departure, '[)') WITH &&
    ) WHERE (cancelled_at IS NULL)
);

-- Проживание
CREATE TABLE stay (
    stay_id          bigint GENERATED ALWAYS AS IDENTITY,
    booking_id       bigint NOT NULL,
    line_no          smallint NOT NULL,
    employee_id      integer NOT NULL,
    checked_in       timestamptz NOT NULL,
    checked_out      timestamptz,
    CONSTRAINT pk_stay PRIMARY KEY (stay_id),
    CONSTRAINT uq_stay UNIQUE (booking_id, line_no),
    CONSTRAINT fk_stay_employee FOREIGN KEY (employee_id)
        REFERENCES employee (employee_id) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT fk_stay_booking_item FOREIGN KEY (booking_id, line_no)
        REFERENCES booking_item (booking_id, line_no) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT ck_stay_times CHECK (isfinite(checked_in) AND (checked_out IS NULL OR (isfinite(checked_out) AND checked_out > checked_in)))
);

-- Услуга
CREATE TABLE service (
    service_id       integer GENERATED ALWAYS AS IDENTITY,
    name             varchar(100) NOT NULL,
    price            numeric(12,2) NOT NULL,
    description      text,
    CONSTRAINT pk_service PRIMARY KEY (service_id),
    CONSTRAINT uq_service UNIQUE (name),
    CONSTRAINT ck_service_price CHECK (price >= 0 AND price <> 'NaN')
);

-- Заказ услуги
CREATE TABLE service_order (
    order_id         bigint GENERATED ALWAYS AS IDENTITY,
    stay_id          bigint NOT NULL,
    service_id       integer NOT NULL,
    employee_id      integer,
    ordered_at       timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
    quantity         integer NOT NULL,
    unit_price       numeric(12,2) NOT NULL,
    status           varchar(16) NOT NULL DEFAULT 'pending',
    CONSTRAINT pk_service_order PRIMARY KEY (order_id),
    CONSTRAINT fk_service_order_stay FOREIGN KEY (stay_id)
        REFERENCES stay (stay_id) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT fk_service_order_service FOREIGN KEY (service_id)
        REFERENCES service (service_id) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT fk_service_order_employee FOREIGN KEY (employee_id)
        REFERENCES employee (employee_id) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT ck_service_order_quantity CHECK (quantity > 0),
    CONSTRAINT ck_service_order_unit_price CHECK (unit_price >= 0 AND unit_price <> 'NaN'),
    CONSTRAINT ck_service_order_status CHECK (status IN ('pending', 'done', 'cancelled'))
);

-- Платёж
CREATE TABLE payment (
    payment_id       bigint GENERATED ALWAYS AS IDENTITY,
    stay_id          bigint NOT NULL,
    paid_at          timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
    amount           numeric(12,2) NOT NULL,
    method           varchar(16) NOT NULL,
    status           varchar(16) NOT NULL DEFAULT 'pending',
    CONSTRAINT pk_payment PRIMARY KEY (payment_id),
    CONSTRAINT fk_payment_stay FOREIGN KEY (stay_id)
        REFERENCES stay (stay_id) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT ck_payment_amount CHECK (amount > 0 AND amount <> 'NaN'),
    CONSTRAINT ck_payment_method CHECK (method IN ('cash', 'card', 'transfer')),
    CONSTRAINT ck_payment_status CHECK (status IN ('pending', 'posted', 'declined'))
);

-- Вид уборки
CREATE TABLE cleaning_type (
    type_id          integer GENERATED ALWAYS AS IDENTITY,
    name             varchar(60) NOT NULL,
    minutes          smallint NOT NULL,
    CONSTRAINT pk_cleaning_type PRIMARY KEY (type_id),
    CONSTRAINT uq_cleaning_type UNIQUE (name),
    CONSTRAINT ck_cleaning_type_minutes CHECK (minutes > 0)
);

-- Задание на уборку
CREATE TABLE cleaning_assignment (
    room_id          integer,
    scheduled_at     timestamptz,
    type_id          integer NOT NULL,
    employee_id      integer NOT NULL,
    finished_at      timestamptz,
    CONSTRAINT pk_cleaning_assignment PRIMARY KEY (room_id, scheduled_at),
    CONSTRAINT fk_cleaning_assignment_room FOREIGN KEY (room_id)
        REFERENCES room (room_id) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT fk_cleaning_assignment_cleaning_type FOREIGN KEY (type_id)
        REFERENCES cleaning_type (type_id) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT fk_cleaning_assignment_employee FOREIGN KEY (employee_id)
        REFERENCES employee (employee_id) ON UPDATE RESTRICT ON DELETE RESTRICT,
    CONSTRAINT ck_cleaning_assignment_times CHECK (finished_at IS NULL OR finished_at >= scheduled_at)
);

-- PK и UNIQUE уже индексированы. Сначала ставим колонки равенства, затем диапазон.
CREATE INDEX ix_room_category_capacity ON room (category_id, capacity);
CREATE INDEX ix_guest_name ON guest (lower(last_name), lower(first_name));
CREATE INDEX ix_booking_guest_created ON booking (guest_id, created_at DESC);
-- Частичный GiST не включает отмены. Этот индекс нужен для полной истории комнаты.
CREATE INDEX ix_item_room_history ON booking_item (room_id, arrival DESC);
CREATE INDEX ix_item_arrival ON booking_item (arrival, room_id) WHERE cancelled_at IS NULL;
CREATE INDEX ix_stay_employee ON stay (employee_id, checked_in DESC);
CREATE INDEX ix_order_stay ON service_order (stay_id, ordered_at DESC);
CREATE INDEX ix_order_service ON service_order (service_id);
CREATE INDEX ix_order_employee ON service_order (employee_id, ordered_at);
CREATE INDEX ix_payment_stay ON payment (stay_id, paid_at DESC);
CREATE INDEX ix_payment_posted ON payment (paid_at) WHERE status = 'posted';
CREATE INDEX ix_cleaning_employee ON cleaning_assignment (employee_id, scheduled_at);
CREATE INDEX ix_cleaning_type ON cleaning_assignment (type_id);

-- Межтабличные правила. Обычный уровень изоляции READ COMMITTED.
-- Изменение комнаты, бронирование и заезд синхронизируются на одной строке room.
CREATE FUNCTION check_item() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog, hotel AS $$
DECLARE
    r hotel.room%ROWTYPE;
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF NEW IS DISTINCT FROM OLD AND EXISTS (
            SELECT FROM stay WHERE (booking_id, line_no) = (OLD.booking_id, OLD.line_no)
        ) THEN
            RAISE EXCEPTION 'Позицию с проживанием менять нельзя'
                USING ERRCODE = '23514', CONSTRAINT = 'item_has_stay';
        END IF;
    END IF;
    IF NEW.cancelled_at IS NULL THEN
        SELECT * INTO r FROM room WHERE room_id = NEW.room_id FOR UPDATE;
        -- Отсутствующий номер отдельно выявит внешний ключ.
        IF r.condition = 'repair' THEN
            RAISE EXCEPTION 'Номер % на ремонте', NEW.room_id
                USING ERRCODE = '23514', CONSTRAINT = 'item_repair';
        END IF;
        IF NEW.guests > r.capacity THEN
            RAISE EXCEPTION 'Гостей %, мест %', NEW.guests, r.capacity
                USING ERRCODE = '23514', CONSTRAINT = 'item_capacity';
        END IF;
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER tr_item BEFORE INSERT OR UPDATE ON booking_item
    FOR EACH ROW EXECUTE FUNCTION check_item();

CREATE FUNCTION check_room_change() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog, hotel AS $$
DECLARE
    today_msk date := (CURRENT_TIMESTAMP AT TIME ZONE 'Europe/Moscow')::date;
BEGIN
    IF (NEW.capacity < OLD.capacity OR NEW.condition = 'repair') AND EXISTS (
        SELECT FROM booking_item i
        LEFT JOIN stay s USING (booking_id, line_no)
        WHERE i.room_id = OLD.room_id AND i.cancelled_at IS NULL
          AND (i.departure > today_msk OR (s.stay_id IS NOT NULL AND s.checked_out IS NULL))
          AND (NEW.capacity < i.guests OR NEW.condition = 'repair')
    ) THEN
        RAISE EXCEPTION 'Изменение нарушит условия бронирования номера %', OLD.room_id
            USING ERRCODE = '23514', CONSTRAINT = 'room_has_guests';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER tr_room BEFORE UPDATE OF condition, capacity ON room
    FOR EACH ROW EXECUTE FUNCTION check_room_change();

-- AFTER даёт штатным CHECK, UNIQUE и FK первыми проверить локальные ограничения.
CREATE FUNCTION check_stay() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog, hotel AS $$
DECLARE
    i hotel.booking_item%ROWTYPE;
    state_now text;
    first_day date := (NEW.checked_in AT TIME ZONE 'Europe/Moscow')::date;
    last_day date := (NEW.checked_out AT TIME ZONE 'Europe/Moscow')::date;
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF (OLD.booking_id, OLD.line_no, OLD.checked_in, OLD.stay_id)
           IS DISTINCT FROM (NEW.booking_id, NEW.line_no, NEW.checked_in, NEW.stay_id)
           OR (OLD.checked_out IS NOT NULL AND NEW.checked_out IS DISTINCT FROM OLD.checked_out)
        THEN
            RAISE EXCEPTION 'Нельзя перенести заезд или повторно оформить выезд'
                USING ERRCODE = '23514', CONSTRAINT = 'stay_fixed';
        END IF;
    END IF;
    SELECT * INTO STRICT i FROM booking_item
     WHERE (booking_id,line_no) = (NEW.booking_id,NEW.line_no) FOR UPDATE;
    SELECT condition INTO STRICT state_now FROM room WHERE room_id = i.room_id FOR UPDATE;
    IF i.cancelled_at IS NOT NULL OR (TG_OP = 'INSERT' AND state_now <> 'ready') THEN
        RAISE EXCEPTION 'Позиция отменена или номер не подготовлен'
            USING ERRCODE = '23514', CONSTRAINT = 'stay_not_ready';
    END IF;
    IF first_day < i.arrival OR first_day >= i.departure OR last_day > i.departure THEN
        RAISE EXCEPTION 'Проживание выходит за пределы позиции'
            USING ERRCODE = '23514', CONSTRAINT = 'stay_outside_dates';
    END IF;
    IF EXISTS (
        SELECT FROM booking_item x JOIN stay s USING (booking_id, line_no)
        WHERE x.room_id = i.room_id AND s.stay_id <> NEW.stay_id
          AND tstzrange(s.checked_in, s.checked_out, '[)')
              && tstzrange(NEW.checked_in, NEW.checked_out, '[)')
    ) THEN
        RAISE EXCEPTION 'Время проживания пересекается с другим заездом'
            USING ERRCODE = '23514', CONSTRAINT = 'stay_collision';
    END IF;
    IF NEW.checked_out IS NOT NULL AND EXISTS (
        SELECT FROM service_order WHERE stay_id = NEW.stay_id AND ordered_at >= NEW.checked_out
    ) THEN
        RAISE EXCEPTION 'Заказ услуги окажется за пределами проживания'
            USING ERRCODE = '23514', CONSTRAINT = 'stay_has_later_order';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER tr_stay AFTER INSERT OR UPDATE ON stay
    FOR EACH ROW EXECUTE FUNCTION check_stay();

CREATE FUNCTION check_order_time() RETURNS trigger
LANGUAGE plpgsql SET search_path = pg_catalog, hotel AS $$
DECLARE
    s hotel.stay%ROWTYPE;
BEGIN
    SELECT * INTO s FROM stay WHERE stay_id = NEW.stay_id FOR UPDATE;
    IF NEW.ordered_at < s.checked_in OR NEW.ordered_at >= s.checked_out THEN
        RAISE EXCEPTION 'Заказ оформлен вне времени проживания'
            USING ERRCODE = '23514', CONSTRAINT = 'order_outside_stay';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER tr_service_order BEFORE INSERT OR UPDATE ON service_order
    FOR EACH ROW EXECUTE FUNCTION check_order_time();

-- Снимок на календарную дату. Номер на уборке можно продать, но ещё нельзя заселить.
CREATE FUNCTION rooms_on(p_day date)
RETURNS TABLE(building_id integer, building_name text, floor_no smallint,
              room_id integer, room_no text, category text, capacity smallint,
              base_rate numeric, condition text, reserved boolean, bookable boolean)
LANGUAGE sql STABLE STRICT AS $$
    SELECT b.building_id, b.name::text, f.floor_no, r.room_id, r.room_no::text,
           c.name::text, r.capacity, r.base_rate, r.condition::text,
           i.booking_id IS NOT NULL, i.booking_id IS NULL AND r.condition <> 'repair'
    FROM hotel.room r
    JOIN hotel.floor f USING (floor_id)
    JOIN hotel.building b USING (building_id)
    JOIN hotel.room_category c USING (category_id)
    LEFT JOIN hotel.booking_item i ON i.room_id = r.room_id
         AND i.cancelled_at IS NULL
         AND daterange(i.arrival, i.departure, '[)') @> p_day
$$;

-- У брони бывает несколько комнат, услуг и платежей. Складываем три потока
-- по отдельности, иначе две услуги и три платежа дадут шесть строк вместо пяти.
CREATE VIEW v_booking_bill AS
WITH nights AS (
    SELECT booking_id, sum((departure - arrival) * nightly_rate) AS amount
    FROM booking_item WHERE cancelled_at IS NULL GROUP BY booking_id
), extras AS (
    SELECT s.booking_id, sum(o.quantity * o.unit_price) AS amount
    FROM stay s JOIN service_order o USING (stay_id)
    WHERE o.status = 'done' GROUP BY s.booking_id
), received AS (
    SELECT s.booking_id, sum(p.amount) AS amount
    FROM stay s JOIN payment p USING (stay_id)
    WHERE p.status = 'posted' GROUP BY s.booking_id
), amounts AS (
    SELECT b.booking_id, b.guest_id, coalesce(n.amount, 0) AS room_total,
           coalesce(e.amount, 0) AS service_total, coalesce(r.amount, 0) AS paid
    FROM booking b
    LEFT JOIN nights n USING (booking_id)
    LEFT JOIN extras e USING (booking_id)
    LEFT JOIN received r USING (booking_id)
)
SELECT booking_id, guest_id, room_total, service_total,
       room_total + service_total AS total, paid, room_total + service_total - paid AS balance
FROM amounts;

COMMIT;
