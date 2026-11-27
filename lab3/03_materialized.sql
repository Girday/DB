-- 3. Сводка завершённых приёмов по больницам и календарным месяцам Москвы.
CREATE MATERIALIZED VIEW IF NOT EXISTS lab3.monthly_hospital_stats AS
SELECT er.hospital_id,
       date_trunc('month', a.starts_at AT TIME ZONE 'Europe/Moscow')::date AS month,
       count(*) AS completed_count,
       sum(a.charged_price) AS charged_total
FROM appointments AS a
JOIN employment_records AS er USING (employment_record_id)
WHERE a.status = 'completed'
GROUP BY er.hospital_id, date_trunc('month', a.starts_at AT TIME ZONE 'Europe/Moscow')::date;

SELECT m.month, h.name AS hospital_name, m.completed_count, m.charged_total
FROM lab3.monthly_hospital_stats AS m
JOIN hospitals AS h USING (hospital_id)
ORDER BY m.month, m.hospital_id;
