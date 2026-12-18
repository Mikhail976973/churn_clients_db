-- =====================================================================
-- Файл:        07_roles.sql
-- Назначение: создание ролей и разграничение прав доступа
-- Функции:     роли db_admin, analyst, client_mgr, auditor;
--              привилегии на таблицы, последовательности, функции
--              и процедуры
-- Автор:       Кушевский М. Ю., группа 251-671
-- =====================================================================

CREATE ROLE db_admin   LOGIN PASSWORD 'admin_pass';
CREATE ROLE analyst    LOGIN PASSWORD 'analyst_pass';
CREATE ROLE client_mgr LOGIN PASSWORD 'client_mgr_pass';
CREATE ROLE auditor    LOGIN PASSWORD 'auditor_pass';

GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES
    IN SCHEMA public TO db_admin;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO db_admin;

GRANT SELECT ON ALL TABLES IN SCHEMA public TO analyst;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO auditor;

GRANT SELECT ON clients, cards, card_activity,
                income_categories, card_categories TO client_mgr;
GRANT UPDATE (dependent_count, education_level, marital_status,
              income_category_id) ON clients TO client_mgr;
GRANT UPDATE (credit_limit) ON cards TO client_mgr;

REVOKE INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public
    FROM analyst, auditor;

-- Функции и процедуры: сначала закрываем доступ всем, затем выдаём адресно
REVOKE EXECUTE ON FUNCTION fn_churn_risk_score(BIGINT) FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION fn_churn_stats(VARCHAR) FROM PUBLIC;
REVOKE EXECUTE ON PROCEDURE sp_change_credit_limit(BIGINT, NUMERIC, TEXT) FROM PUBLIC;
REVOKE EXECUTE ON PROCEDURE sp_apply_risk_policy(INTEGER, NUMERIC) FROM PUBLIC;

GRANT EXECUTE ON FUNCTION fn_churn_risk_score(BIGINT) TO db_admin, analyst;
GRANT EXECUTE ON FUNCTION fn_churn_stats(VARCHAR) TO db_admin, analyst;
GRANT EXECUTE ON PROCEDURE sp_change_credit_limit(BIGINT, NUMERIC, TEXT) TO db_admin;
GRANT EXECUTE ON PROCEDURE sp_apply_risk_policy(INTEGER, NUMERIC) TO db_admin;
