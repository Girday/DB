-- 2.1. Журнал записи на приём для регистратуры.
CREATE OR REPLACE VIEW lab3.appointment_register AS
SELECT a.appointment_id, a.starts_at, a.status,
       p.medical_record_number, p.full_name AS patient_name,
       d.full_name AS doctor_name, h.name AS hospital_name,
       s.name AS service_name, a.charged_price
FROM appointments AS a
JOIN patients AS p USING (patient_id)
JOIN services AS s USING (service_id)
JOIN employment_records AS er USING (employment_record_id)
JOIN employment_books AS eb USING (employment_book_id)
JOIN doctors AS d USING (doctor_id)
JOIN hospitals AS h USING (hospital_id);

-- 2.2. Найти приёмы, на которые приходится не меньше половины стоимости
-- завершённых приёмов пациента.
SELECT medical_record_number, appointment_id, charged_price, patient_total, share_pct
FROM lab3.appointment_cost_shares
WHERE 2 * charged_price >= patient_total AND patient_total > 0
ORDER BY medical_record_number, share_pct DESC, appointment_id;

-- 2.3. Представление для переноса времени запланированных приёмов.
CREATE OR REPLACE VIEW lab3.scheduled_appointments AS
SELECT appointment_id, starts_at, status
FROM appointments
WHERE status = 'scheduled'
WITH CHECK OPTION;
