-- Инструменты только для тестового стенда. Отдельная схема для замеров.
BEGIN;
CREATE SCHEMA bench;
CREATE TABLE bench.samples (
    op integer NOT NULL,
    session_no integer NOT NULL,
    elapsed_ms numeric NOT NULL,
    rows_processed integer NOT NULL CHECK (rows_processed > 0),
    warmup boolean NOT NULL
);

CREATE FUNCTION bench.measure(op integer, session_no integer, shift_days integer,
                              ref integer, warmup boolean) RETURNS void
LANGUAGE plpgsql SET search_path = pg_catalog, hotel AS $$
DECLARE
    t0 timestamptz;
    t1 timestamptz;
    day_of_stay date := DATE '2026-01-01' + shift_days;
    affected integer;
BEGIN
    IF op = 1 THEN
        t0 := clock_timestamp();
        PERFORM building_name, floor_no, room_no, category, capacity, base_rate,
                CASE condition WHEN 'ready' THEN 'готов' ELSE 'уборка' END
        FROM rooms_on(day_of_stay)
        WHERE bookable
        ORDER BY building_id, floor_no, room_no;
        t1 := clock_timestamp();
        GET DIAGNOSTICS affected = ROW_COUNT;
    ELSIF op = 2 THEN
        -- Вложенный блок откатывает успешную вставку вне измеряемого интервала.
        -- Для каждого сеанса одна своя комната и одна своя бронь.
        BEGIN
            t0 := clock_timestamp();
            INSERT INTO booking_item (booking_id, line_no, room_id, arrival, departure,
                                      guests, nightly_rate)
            VALUES (1 + session_no, 3, 1 + session_no, day_of_stay + 365,
                    day_of_stay + 368, 2, 4000);
            t1 := clock_timestamp();
            GET DIAGNOSTICS affected = ROW_COUNT;
            RAISE EXCEPTION USING ERRCODE = 'P9001', MESSAGE = 'Откат тестовой вставки';
        EXCEPTION WHEN SQLSTATE 'P9001' THEN
            NULL;
        END;
    ELSIF op = 3 THEN
        t0 := clock_timestamp();
        PERFORM booking_id, room_total, service_total, total, paid, balance
        FROM v_booking_bill WHERE booking_id = ref;
        t1 := clock_timestamp();
        GET DIAGNOSTICS affected = ROW_COUNT;
    ELSIF op = 4 THEN
        t0 := clock_timestamp();
        PERFORM b.name, count(r.room_id),
                count(*) FILTER (WHERE r.reserved),
                round(100.0 * count(*) FILTER (WHERE r.reserved)
                      / nullif(count(r.room_id), 0), 2),
                count(*) FILTER (WHERE r.condition = 'repair'),
                count(*) FILTER (WHERE r.bookable)
        FROM building b LEFT JOIN rooms_on(day_of_stay) r USING (building_id)
        GROUP BY b.building_id, b.name ORDER BY b.building_id;
        t1 := clock_timestamp();
        GET DIAGNOSTICS affected = ROW_COUNT;
    ELSE
        RAISE EXCEPTION 'Неизвестная операция %', op;
    END IF;
    IF (op IN (2,3) AND affected <> 1) OR (op = 4 AND affected <> 3) THEN
        RAISE EXCEPTION 'Неожиданное число строк для П%: %', op, affected;
    END IF;
    INSERT INTO bench.samples VALUES
        (op, session_no, 1000 * extract(epoch FROM t1 - t0), affected, warmup);
END $$;
COMMIT;
