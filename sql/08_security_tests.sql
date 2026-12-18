-- =====================================================================
-- Файл:        08_security_tests.sql
-- Назначение: ролевое тестирование доступа
-- Функции:     10 сценариев (6 положительных, 4 отрицательных)
-- Автор:       Кушевский М. Ю., группа 251-671
-- =====================================================================

-- 1. analyst читает клиентов — разрешено
SET ROLE analyst;
SELECT COUNT(*) FROM clients;
RESET ROLE;

-- 2. analyst вызывает отчётную функцию — разрешено
SET ROLE analyst;
SELECT * FROM fn_churn_stats('Blue');
RESET ROLE;

-- 3. client_mgr меняет число иждивенцев — разрешено
SET ROLE client_mgr;
UPDATE clients SET dependent_count = 4 WHERE client_id = 768805383;
RESET ROLE;

-- 4. client_mgr меняет кредитный лимит — разрешено
SET ROLE client_mgr;
UPDATE cards SET credit_limit = 21000 WHERE card_id = 768805383;
RESET ROLE;

-- 5. client_mgr меняет статус клиента — запрещено (запрет столбца)
SET ROLE client_mgr;
UPDATE clients SET attrition_flag = 'Attrited Customer'
 WHERE client_id = 768805383;
RESET ROLE;

-- 6. analyst удаляет активность — запрещено (нет DELETE)
SET ROLE analyst;
DELETE FROM card_activity WHERE card_id = 768805383;
RESET ROLE;

-- 7. auditor вставляет клиента — запрещено (нет INSERT)
SET ROLE auditor;
INSERT INTO clients (client_id, age, gender, dependent_count,
                     education_level, marital_status, income_category_id,
                     months_on_book, total_relationship_count,
                     attrition_flag)
VALUES (111111111, 30, 'M', 0, 'Graduate', 'Single', 1, 12, 1,
        'Existing Customer');
RESET ROLE;

-- 8. analyst вызывает процедуру изменения лимита — запрещено
SET ROLE analyst;
CALL sp_change_credit_limit(768805383, 20000, 'тест', NULL);
RESET ROLE;

-- 9. auditor вызывает отчётную функцию — запрещено
SET ROLE auditor;
SELECT * FROM fn_churn_stats(NULL);
RESET ROLE;

-- 10. db_admin меняет лимит — разрешено
SET ROLE db_admin;
UPDATE cards SET credit_limit = 22000 WHERE card_id = 768805383;
RESET ROLE;
