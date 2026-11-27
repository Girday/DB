\set ON_ERROR_STOP on
BEGIN;
SET LOCAL search_path TO public;
CREATE SCHEMA IF NOT EXISTS lab3;
\ir 01_analytics.sql
\ir 02_views.sql
\ir 03_materialized.sql
COMMIT;
