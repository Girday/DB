-- 1.1. Популярность услуг внутри специальности по числу завершённых приёмов.
WITH service_counts AS (
    SELECT s.specialty_id, s.service_id, s.name AS service_name,
           count(a.appointment_id) AS completed_count
    FROM services AS s
    LEFT JOIN appointments AS a
        ON a.service_id = s.service_id AND a.status = 'completed'
    GROUP BY s.specialty_id, s.service_id, s.name
)
SELECT sp.name AS specialty, sc.service_id, sc.service_name, sc.completed_count,
       dense_rank() OVER (
           PARTITION BY sc.specialty_id ORDER BY sc.completed_count DESC
       ) AS place
FROM service_counts AS sc
JOIN specialties AS sp USING (specialty_id)
ORDER BY specialty, place, service_id;

-- 1.2. Время между последовательными завершёнными приёмами пациента.
WITH visits AS (
    SELECT a.patient_id, a.appointment_id, a.starts_at,
           lag(a.starts_at) OVER (
               PARTITION BY a.patient_id ORDER BY a.starts_at, a.appointment_id
           ) AS previous_start
    FROM appointments AS a
    WHERE a.status = 'completed'
)
SELECT p.medical_record_number, v.appointment_id, v.starts_at,
       v.previous_start, v.starts_at - v.previous_start AS time_since_previous
FROM visits AS v
JOIN patients AS p USING (patient_id)
ORDER BY p.medical_record_number, v.starts_at, v.appointment_id;

-- 1.3. Доля стоимости каждого завершённого приёма в общей стоимости приёмов пациента.
-- Запрос сохранён в представлении для повторного использования в пункте 2.2.
CREATE OR REPLACE VIEW lab3.appointment_cost_shares AS
WITH costs AS (
    SELECT patient_id, appointment_id, starts_at, charged_price,
           sum(charged_price) OVER (PARTITION BY patient_id) AS patient_total
    FROM appointments
    WHERE status = 'completed'
)
SELECT p.medical_record_number, c.patient_id, c.appointment_id, c.starts_at,
       c.charged_price, c.patient_total,
       round(100 * c.charged_price / nullif(c.patient_total, 0), 2) AS share_pct
FROM costs AS c
JOIN patients AS p USING (patient_id);

SELECT *
FROM lab3.appointment_cost_shares
ORDER BY medical_record_number, starts_at, appointment_id;
