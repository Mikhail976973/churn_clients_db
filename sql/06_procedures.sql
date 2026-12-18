-- =====================================================================
-- Файл:        06_procedures.sql
-- Назначение: процедуры изменения кредитных лимитов
-- Функции:     П1 — изменение лимита одной карты;
--              П2 — пакетная корректировка по риску оттока
-- Автор:       Кушевский М. Ю., группа 251-671
-- =====================================================================

-- ---------------------------------------------------------------------
-- П1. Безопасное изменение кредитного лимита карты
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_change_credit_limit(
    p_card_id    BIGINT,
    p_new_limit  NUMERIC,
    p_reason     TEXT,
    OUT p_result TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_category SMALLINT;
    v_current  NUMERIC(12,2);
    v_debt     NUMERIC(12,2);
    v_min      NUMERIC(12,2);
BEGIN
    SELECT card_category_id, credit_limit, total_revolving_bal
      INTO v_category, v_current, v_debt
      FROM cards
     WHERE card_id = p_card_id;

    IF NOT FOUND THEN
        p_result := format('Карта %s не найдена', p_card_id);
        RETURN;
    END IF;

    SELECT min_credit_limit INTO v_min
      FROM card_categories
     WHERE card_category_id = v_category;

    IF p_new_limit < v_min THEN
        p_result := format(
            'Отказ: лимит %s ниже минимума категории (%s)',
            p_new_limit, v_min);
        RETURN;
    END IF;

    IF p_new_limit < v_debt THEN
        p_result := format(
            'Отказ: лимит %s ниже текущей задолженности (%s)',
            p_new_limit, v_debt);
        RETURN;
    END IF;

    BEGIN
        UPDATE cards SET credit_limit = p_new_limit
         WHERE card_id = p_card_id;

        p_result := format('Карта %s: лимит %s -> %s, причина: %s',
                           p_card_id, v_current, p_new_limit,
                           COALESCE(p_reason, 'не указана'));
    EXCEPTION WHEN OTHERS THEN
        p_result := 'Ошибка, изменения отменены: ' || SQLERRM;
    END;
END;
$$;

-- ---------------------------------------------------------------------
-- П2. Пакетное снижение лимитов клиентам с высоким риском
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_apply_risk_policy(
    p_limit    INTEGER,
    p_percent  NUMERIC,
    OUT p_updated INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
    r     RECORD;
    v_new NUMERIC(12,2);
BEGIN
    p_updated := 0;

    FOR r IN
        SELECT k.card_id, k.credit_limit, k.total_revolving_bal,
               cc.min_credit_limit
          FROM clients c
          JOIN cards k ON k.client_id = c.client_id
          JOIN card_categories cc ON cc.card_category_id = k.card_category_id
         WHERE c.attrition_flag = 'Existing Customer'
         ORDER BY fn_churn_risk_score(c.client_id) DESC
         LIMIT p_limit
    LOOP
        v_new := ROUND(r.credit_limit * (1 - p_percent / 100.0), 2);

        IF v_new < r.min_credit_limit THEN
            v_new := r.min_credit_limit;
        END IF;
        IF v_new < r.total_revolving_bal THEN
            v_new := r.total_revolving_bal;
        END IF;

        IF v_new <> r.credit_limit THEN
            UPDATE cards SET credit_limit = v_new
             WHERE card_id = r.card_id;
            p_updated := p_updated + 1;
        END IF;
    END LOOP;

    RAISE NOTICE 'Изменено карт: %', p_updated;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Ошибка, изменения отменены: %', SQLERRM;
    RAISE;
END;
$$;
