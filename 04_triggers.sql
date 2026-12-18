-- =====================================================================
-- Файл:        04_triggers.sql
-- Назначение: триггеры автоматизации бизнес-правил
-- Функции:     Т1 — проверка лимита; Т2 — каскад при смене минимума;
--              Т3 — защита клиента от удаления
-- Автор:       Кушевский М. Ю., группа 251-671
-- =====================================================================

-- ---------------------------------------------------------------------
-- Т1. Проверка бизнес-правил перед вставкой или изменением карты
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION trg_cards_check_limit_fn()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_min_limit NUMERIC(12,2);
BEGIN
    SELECT min_credit_limit INTO v_min_limit
      FROM card_categories
     WHERE card_category_id = NEW.card_category_id;

    IF v_min_limit IS NULL THEN
        RAISE EXCEPTION 'Категория карты % отсутствует в справочнике',
            NEW.card_category_id;
    END IF;

    IF NEW.credit_limit < v_min_limit THEN
        RAISE EXCEPTION 'Лимит % ниже минимального для категории %',
            NEW.credit_limit, v_min_limit
            USING HINT = 'Увеличьте лимит или измените категорию карты';
    END IF;

    IF NEW.total_revolving_bal > NEW.credit_limit THEN
        RAISE EXCEPTION 'Задолженность % превышает кредитный лимит %',
            NEW.total_revolving_bal, NEW.credit_limit;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_cards_check_limit
BEFORE INSERT OR UPDATE ON cards
FOR EACH ROW EXECUTE FUNCTION trg_cards_check_limit_fn();

-- ---------------------------------------------------------------------
-- Т2. Каскадное обновление карт при повышении минимального лимита
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION trg_card_categories_cascade_fn()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.min_credit_limit > OLD.min_credit_limit THEN
        UPDATE cards
           SET credit_limit = GREATEST(NEW.min_credit_limit,
                                       total_revolving_bal)
         WHERE card_category_id = NEW.card_category_id
           AND credit_limit < NEW.min_credit_limit;
    END IF;
    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_card_categories_cascade
AFTER UPDATE OF min_credit_limit ON card_categories
FOR EACH ROW EXECUTE FUNCTION trg_card_categories_cascade_fn();

-- ---------------------------------------------------------------------
-- Т3. Запрет удаления клиента, у которого есть карты
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION trg_clients_protect_delete_fn()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_cards INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_cards
      FROM cards
     WHERE client_id = OLD.client_id;

    IF v_cards > 0 THEN
        RAISE EXCEPTION 'Нельзя удалить клиента %: у него карт — %',
            OLD.client_id, v_cards
            USING HINT = 'Сначала удалите карты клиента';
    END IF;

    RETURN OLD;
END;
$$;

CREATE TRIGGER trg_clients_protect_delete
BEFORE DELETE ON clients
FOR EACH ROW EXECUTE FUNCTION trg_clients_protect_delete_fn();
