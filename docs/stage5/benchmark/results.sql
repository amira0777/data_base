\pset pager off
SET search_path = hotel, public;
SELECT current_setting('server_version') AS version,
       current_setting('shared_buffers') AS buffers, current_setting('jit') AS jit;

SELECT (SELECT count(*) FROM building) AS buildings,
       (SELECT count(*) FROM floor) AS floors,
       (SELECT count(*) FROM room_category) AS categories,
       (SELECT count(*) FROM room) AS rooms,
       (SELECT count(*) FROM guest) AS guests,
       (SELECT count(*) FROM employee) AS employees,
       (SELECT count(*) FROM booking) AS bookings,
       (SELECT count(*) FROM booking_item) AS items,
       (SELECT count(*) FROM stay) AS stays,
       (SELECT count(*) FROM service) AS services,
       (SELECT count(*) FROM service_order) AS orders,
       (SELECT count(*) FROM payment) AS payments,
       (SELECT count(*) FROM cleaning_type) AS cleaning_types,
       (SELECT count(*) FROM cleaning_assignment) AS tasks;

DO $$
BEGIN
    IF (SELECT count(*) FROM booking_item) <> 27500
       OR EXISTS (SELECT FROM booking_item WHERE line_no > 2)
       OR (SELECT count(*) FROM bench.samples WHERE NOT warmup) <> 1600
       OR (SELECT count(*) FROM (SELECT op, session_no FROM bench.samples
           WHERE NOT warmup GROUP BY op, session_no HAVING count(*) = 40) AS successful) <> 40
    THEN
        RAISE EXCEPTION 'Не все измерения завершены или не сработал откат';
    END IF;
END $$;

SELECT op, count(DISTINCT session_no) AS clients, count(*) AS calls,
       percentile_disc(0.50) WITHIN GROUP (ORDER BY elapsed_ms) AS p50_ms,
       percentile_disc(0.95) WITHIN GROUP (ORDER BY elapsed_ms) AS p95_ms,
       max(elapsed_ms) AS max_ms, target_ms,
       count(*) FILTER (WHERE elapsed_ms <= target_ms) AS within_target
FROM bench.samples JOIN (VALUES (1,200), (2,500), (3,200), (4,1000)) AS limits(op,target_ms)
USING (op) WHERE NOT warmup GROUP BY op, target_ms ORDER BY op;
