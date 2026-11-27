\set ON_ERROR_STOP on
BEGIN;
SET LOCAL search_path TO public;
SET LOCAL TIME ZONE 'Europe/Moscow';

-- Три услуги одной специальности с ожидаемым рейтингом 1, 1, 2.
INSERT INTO specialties (name) VALUES ('Контроль ЛР3')
RETURNING specialty_id AS control_specialty \gset

INSERT INTO services (specialty_id, name, price)
VALUES (:control_specialty, 'Услуга А', 0),
       (:control_specialty, 'Услуга Б', 0),
       (:control_specialty, 'Услуга В', 100);

INSERT INTO patients (medical_record_number, full_name, birth_date)
VALUES ('ЛР3-НУЛЬ', 'Контрольный пациент', '1990-01-01')
RETURNING patient_id AS control_patient \gset

INSERT INTO doctors (specialty_id, full_name)
VALUES (:control_specialty, 'Контрольный врач А'),
       (:control_specialty, 'Контрольный врач Б');

INSERT INTO employment_books (doctor_id)
SELECT doctor_id FROM doctors WHERE specialty_id = :control_specialty;

INSERT INTO employment_records (employment_book_id, hospital_id, job_title)
SELECT eb.employment_book_id, h.hospital_id, 'Врач'
FROM employment_books AS eb
JOIN doctors AS d USING (doctor_id)
CROSS JOIN (SELECT min(hospital_id) AS hospital_id FROM hospitals) AS h
WHERE d.specialty_id = :control_specialty;

-- Для одинакового времени используем две разные записи о работе.
WITH jobs AS (
    SELECT employment_record_id,
           row_number() OVER (ORDER BY employment_record_id) AS position
    FROM employment_records
    JOIN employment_books USING (employment_book_id)
    JOIN doctors USING (doctor_id)
    WHERE specialty_id = :control_specialty
), control_services AS (
    SELECT service_id, row_number() OVER (ORDER BY name) AS position
    FROM services
    WHERE specialty_id = :control_specialty AND price = 0
)
INSERT INTO appointments (patient_id, employment_record_id, service_id,
                          starts_at, status, charged_price)
SELECT :control_patient, j.employment_record_id, s.service_id,
       '2026-12-01 11:00+03', 'completed', 0
FROM jobs AS j
JOIN control_services AS s USING (position);

-- Ожидаем две строки в хронологии: NULL для первого интервала и 00:00:00
-- для второго. Обе строки долей должны иметь сумму 0 и долю NULL.
\ir 01_analytics.sql

ROLLBACK;
