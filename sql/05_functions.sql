-- =====================================================================
-- Файл:        05_functions.sql
-- Назначение: функции расчёта и отчётности
-- Функции:     Ф1 — балл риска оттока; Ф2 — сводка по категориям карт
-- Автор:       Кушевский М. Ю., группа 251-671
-- =====================================================================

-- ---------------------------------------------------------------------
-- Ф1. Балл риска оттока клиента (0–100, 8 факторов)
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_churn_risk_score(p_client_id BIGINT)
RETURNS NUMERIC(5,2)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_inactive   SMALLINT;
    v_contacts   SMALLINT;
    v_amt_chng   NUMERIC(8,4);
    v_ct_chng    NUMERIC(8,4);
    v_util       NUMERIC(6,4);
    v_mob        SMALLINT;
    v_rel        SMALLINT;
    v_trans_ct   BIGINT;
    v_debt       NUMERIC(12,2);
    v_score      NUMERIC(6,2) := 0;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM clients WHERE client_id = p_client_id) THEN
        RAISE EXCEPTION 'Клиент % не найден', p_client_id
            USING ERRCODE = 'P0002';
    END IF;

    SELECT COALESCE(MAX(a.months_inactive_12_mon), 0),
           COALESCE(MAX(a.contacts_count_12_mon), 0),
           COALESCE(MIN(a.total_amt_chng_q4_q1), 1),
           COALESCE(MIN(a.total_ct_chng_q4_q1), 1),
           COALESCE(MAX(k.avg_utilization_ratio), 0),
           c.months_on_book,
           c.total_relationship_count,
           COALESCE(SUM(a.total_trans_ct), 0),
           COALESCE(SUM(k.total_revolving_bal), 0)
      INTO v_inactive, v_contacts, v_amt_chng, v_ct_chng, v_util,
           v_mob, v_rel, v_trans_ct, v_debt
      FROM clients c
      LEFT JOIN cards k         ON k.client_id = c.client_id
      LEFT JOIN card_activity a ON a.card_id = k.card_id
     WHERE c.client_id = p_client_id
     GROUP BY c.months_on_book, c.total_relationship_count;

    v_score := v_score + CASE
        WHEN v_inactive >= 4 THEN 20
        WHEN v_inactive >= 2 THEN 10
        ELSE 0 END;

    v_score := v_score + CASE
        WHEN v_contacts >= 4 THEN 12
        WHEN v_contacts >= 2 THEN 5
        ELSE 0 END;

    v_score := v_score + CASE
        WHEN v_amt_chng < 0.8 THEN 15
        WHEN v_amt_chng < 1.0 THEN 8
        ELSE 0 END;

    v_score := v_score + CASE
        WHEN v_ct_chng < 0.8 THEN 10
        WHEN v_ct_chng < 1.0 THEN 5
        ELSE 0 END;

    v_score := v_score + CASE
        WHEN v_util > 0.7 THEN 12
        WHEN v_util > 0.3 THEN 8
        WHEN v_util > 0   THEN 5
        ELSE 0 END;

    v_score := v_score + CASE
        WHEN v_mob < 24 THEN 10
        WHEN v_mob <= 60 THEN 5
        ELSE 0 END;

    v_score := v_score + CASE
        WHEN v_rel = 1 THEN 10
        WHEN v_rel = 2 THEN 5
        ELSE 0 END;

    IF v_trans_ct = 0 AND v_debt = 0 THEN
        v_score := v_score + 8;
    END IF;

    IF v_score > 100 THEN
        v_score := 100;
    END IF;

    RETURN ROUND(v_score, 2);
END;
$$;

COMMENT ON FUNCTION fn_churn_risk_score(BIGINT)
    IS 'Балл риска оттока клиента по 8 факторам, 0-100';

-- ---------------------------------------------------------------------
-- Ф2. Сводка по категориям карт
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_churn_stats(p_category VARCHAR DEFAULT NULL)
RETURNS TABLE (
    card_category     VARCHAR,
    clients_total     BIGINT,
    attrited_total    BIGINT,
    churn_rate        NUMERIC(6,4),
    avg_credit_limit  NUMERIC(12,2),
    avg_revolving     NUMERIC(12,2),
    avg_utilization   NUMERIC(6,4),
    avg_inactive      NUMERIC(4,2)
)
LANGUAGE sql
STABLE
AS $$
    SELECT cc.category_name,
           COUNT(DISTINCT c.client_id),
           COUNT(DISTINCT c.client_id) FILTER (
               WHERE c.attrition_flag = 'Attrited Customer'),
           ROUND(
               COUNT(DISTINCT c.client_id) FILTER (
                   WHERE c.attrition_flag = 'Attrited Customer')::numeric
               / NULLIF(COUNT(DISTINCT c.client_id), 0), 4),
           ROUND(AVG(k.credit_limit), 2),
           ROUND(AVG(k.total_revolving_bal), 2),
           ROUND(AVG(k.avg_utilization_ratio), 4),
           ROUND(AVG(a.months_inactive_12_mon), 2)
      FROM card_categories cc
      JOIN cards k             ON k.card_category_id = cc.card_category_id
      JOIN clients c           ON c.client_id = k.client_id
      LEFT JOIN card_activity a ON a.card_id = k.card_id
     WHERE p_category IS NULL OR cc.category_name = p_category
     GROUP BY cc.category_name
     ORDER BY cc.category_name;
$$;

COMMENT ON FUNCTION fn_churn_stats(VARCHAR)
    IS 'Сводка по оттоку в разрезе категорий карт';
