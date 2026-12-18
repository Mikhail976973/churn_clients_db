-- =====================================================================
-- Файл:        02_seed.sql
-- Назначение: заполнение справочников
-- Функции:     доходные группы и категории карт
-- Автор:       Кушевский М. Ю., группа 251-671
-- =====================================================================

INSERT INTO income_categories
    (income_category_id, category_name, lower_bound, upper_bound)
VALUES
    (1, 'Less than $40K', NULL,       40000.00),
    (2, '$40K - $60K',    40000.00,   60000.00),
    (3, '$60K - $80K',    60000.00,   80000.00),
    (4, '$80K - $120K',   80000.00,  120000.00),
    (5, '$120K +',       120000.00,      NULL),
    (6, 'Unknown',           NULL,       NULL)
ON CONFLICT (income_category_id) DO NOTHING;

-- Минимальные лимиты не превышают фактического минимума по выгрузке
INSERT INTO card_categories
    (card_category_id, category_name, min_credit_limit)
VALUES
    (1, 'Blue',      1000.00),
    (2, 'Silver',    3000.00),
    (3, 'Gold',      3000.00),
    (4, 'Platinum', 15000.00)
ON CONFLICT (card_category_id) DO NOTHING;
