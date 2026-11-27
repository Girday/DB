\set ON_ERROR_STOP on
BEGIN;
SET LOCAL search_path TO public;
SET LOCAL TIME ZONE 'Europe/Moscow';

-- Используем запланированный приём из исходных данных ЛР1.
SELECT a.appointment_id AS demo_id
FROM appointments AS a
JOIN patients AS p USING (patient_id)
WHERE p.medical_record_number = 'МК-000123'
  AND a.starts_at = '2026-10-05 10:00+03' AND a.status = 'scheduled'
ORDER BY a.appointment_id
LIMIT 1
\gset

-- 2.1 и 2.3. Перенос через VIEW сразу отражается в таблице и в журнале.
SELECT appointment_id, starts_at, status
FROM lab3.appointment_register WHERE appointment_id = :demo_id;

UPDATE lab3.scheduled_appointments
SET starts_at = starts_at + interval '15 minutes'
WHERE appointment_id = :demo_id;

SELECT appointment_id, starts_at, status
FROM lab3.appointment_register WHERE appointment_id = :demo_id;

CREATE TEMP TABLE demo_appointment AS SELECT :demo_id::bigint AS appointment_id;

DO $$
DECLARE
    demo_id bigint := (SELECT appointment_id FROM demo_appointment);
BEGIN
    IF (SELECT starts_at FROM appointments WHERE appointment_id = demo_id)
       IS DISTINCT FROM '2026-10-05 10:15+03'::timestamptz THEN
        RAISE EXCEPTION 'Перенос через представление не применился';
    END IF;

    BEGIN
        UPDATE lab3.scheduled_appointments
        SET status = 'cancelled'
        WHERE appointment_id = demo_id;
        RAISE EXCEPTION 'Ожидался отказ WITH CHECK OPTION';
    EXCEPTION
        WHEN with_check_option_violation THEN
            RAISE NOTICE 'WITH CHECK OPTION отклонил смену статуса (SQLSTATE %)', SQLSTATE;
    END;

    IF (SELECT status FROM appointments WHERE appointment_id = demo_id)
       IS DISTINCT FROM 'scheduled' THEN
        RAISE EXCEPTION 'После отказа статус изменился';
    END IF;
END;
$$;

-- 4. Сначала синхронизируем снимок для чистой исходной точки.
REFRESH MATERIALIZED VIEW lab3.monthly_hospital_stats;
CREATE TEMP TABLE demo_snapshot AS TABLE lab3.monthly_hospital_stats;

-- Допустимое изменение выполняем напрямую в таблице.
UPDATE appointments
SET status = 'completed', charged_price = 500
WHERE appointment_id = :demo_id;

SELECT appointment_id, status, charged_price
FROM lab3.appointment_register WHERE appointment_id = :demo_id;

SELECT er.hospital_id AS demo_hospital
FROM appointments AS a
JOIN employment_records AS er USING (employment_record_id)
WHERE a.appointment_id = :demo_id
\gset

SELECT 'До REFRESH' AS stage, completed_count, charged_total
FROM lab3.monthly_hospital_stats
WHERE hospital_id = :demo_hospital AND month = DATE '2026-10-01';

-- Сохраняем снимок, чтобы сравнить его с исходным после обновления.
CREATE TEMP TABLE demo_stale AS TABLE lab3.monthly_hospital_stats;
REFRESH MATERIALIZED VIEW lab3.monthly_hospital_stats;

SELECT 'После REFRESH' AS stage, completed_count, charged_total
FROM lab3.monthly_hospital_stats
WHERE hospital_id = :demo_hospital AND month = DATE '2026-10-01';

DO $$
DECLARE
    demo_hospital bigint := (
        SELECT er.hospital_id FROM appointments AS a
        JOIN employment_records AS er USING (employment_record_id)
        JOIN demo_appointment AS d USING (appointment_id)
    );
BEGIN
    IF EXISTS (TABLE demo_snapshot EXCEPT TABLE demo_stale)
       OR EXISTS (TABLE demo_stale EXCEPT TABLE demo_snapshot) THEN
        RAISE EXCEPTION 'Снимок изменился без REFRESH';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM lab3.monthly_hospital_stats AS current_stats
        LEFT JOIN demo_snapshot AS previous_stats USING (hospital_id, month)
        WHERE current_stats.hospital_id = demo_hospital
          AND current_stats.month = DATE '2026-10-01'
          AND current_stats.completed_count = coalesce(previous_stats.completed_count, 0) + 1
          AND current_stats.charged_total = coalesce(previous_stats.charged_total, 0) + 500
    ) THEN
        RAISE EXCEPTION 'После REFRESH ожидалось увеличение на один приём и 500 рублей';
    END IF;
END;
$$;

ROLLBACK;
