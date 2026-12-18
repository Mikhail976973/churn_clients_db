-- =====================================================================
-- Файл:        01_schema.sql
-- Назначение: создание схемы базы данных
-- Функции:     5 таблиц, ограничения целостности, вычисляемые столбцы,
--              индексы по внешним ключам
-- Автор:       Кушевский М. Ю., группа 251-671
-- =====================================================================

DROP TABLE IF EXISTS card_activity       CASCADE;
DROP TABLE IF EXISTS cards               CASCADE;
DROP TABLE IF EXISTS clients             CASCADE;
DROP TABLE IF EXISTS card_categories     CASCADE;
DROP TABLE IF EXISTS income_categories   CASCADE;

CREATE TABLE income_categories (
    income_category_id SMALLINT     PRIMARY KEY,
    category_name      VARCHAR(20)  NOT NULL UNIQUE,
    lower_bound        NUMERIC(10,2),
    upper_bound        NUMERIC(10,2),
    CONSTRAINT chk_income_bounds CHECK (
        lower_bound IS NULL OR upper_bound IS NULL
        OR lower_bound < upper_bound)
);

CREATE TABLE card_categories (
    card_category_id  SMALLINT      PRIMARY KEY,
    category_name     VARCHAR(20)   NOT NULL UNIQUE,
    min_credit_limit  NUMERIC(12,2) NOT NULL,
    CONSTRAINT chk_card_cat_limit CHECK (min_credit_limit > 0)
);

CREATE TABLE clients (
    client_id                 BIGINT      PRIMARY KEY,
    age                       SMALLINT    NOT NULL,
    gender                    CHAR(1)     NOT NULL,
    dependent_count           SMALLINT    NOT NULL DEFAULT 0,
    education_level           VARCHAR(20) NOT NULL,
    marital_status            VARCHAR(10) NOT NULL,
    income_category_id        SMALLINT    NOT NULL
        REFERENCES income_categories(income_category_id),
    months_on_book            SMALLINT    NOT NULL,
    total_relationship_count  SMALLINT    NOT NULL,
    attrition_flag            VARCHAR(20) NOT NULL,
    CONSTRAINT chk_age     CHECK (age BETWEEN 18 AND 100),
    CONSTRAINT chk_gender  CHECK (gender IN ('M', 'F')),
    CONSTRAINT chk_dep     CHECK (dependent_count BETWEEN 0 AND 20),
    CONSTRAINT chk_edu     CHECK (education_level IN (
        'Graduate', 'High School', 'Uneducated', 'College',
        'Post-Graduate', 'Doctorate', 'Unknown')),
    CONSTRAINT chk_marital CHECK (marital_status IN (
        'Married', 'Single', 'Divorced', 'Unknown')),
    CONSTRAINT chk_mob     CHECK (months_on_book >= 0),
    CONSTRAINT chk_rel     CHECK (total_relationship_count BETWEEN 1 AND 10),
    CONSTRAINT chk_attr    CHECK (attrition_flag IN (
        'Attrited Customer', 'Existing Customer'))
);

CREATE TABLE cards (
    card_id              BIGINT        PRIMARY KEY
        GENERATED ALWAYS AS IDENTITY,
    client_id            BIGINT        NOT NULL
        REFERENCES clients(client_id),
    card_category_id     SMALLINT      NOT NULL
        REFERENCES card_categories(card_category_id),
    credit_limit         NUMERIC(12,2) NOT NULL,
    total_revolving_bal  NUMERIC(12,2) NOT NULL DEFAULT 0,
    avg_open_to_buy      NUMERIC(12,2) GENERATED ALWAYS AS
        (credit_limit - total_revolving_bal) STORED,
    avg_utilization_ratio NUMERIC(6,4) GENERATED ALWAYS AS
        (ROUND(total_revolving_bal / NULLIF(credit_limit, 0), 4)) STORED,
    CONSTRAINT chk_limit CHECK (credit_limit > 0),
    CONSTRAINT chk_bal   CHECK (total_revolving_bal >= 0
        AND total_revolving_bal <= credit_limit)
);

CREATE TABLE card_activity (
    activity_id              BIGINT        PRIMARY KEY
        GENERATED ALWAYS AS IDENTITY,
    card_id                  BIGINT        NOT NULL
        REFERENCES cards(card_id) ON DELETE CASCADE,
    period_month             DATE          NOT NULL,
    months_inactive_12_mon   SMALLINT      NOT NULL,
    contacts_count_12_mon    SMALLINT      NOT NULL,
    total_trans_amt          NUMERIC(12,2) NOT NULL,
    total_trans_ct           INTEGER       NOT NULL,
    total_amt_chng_q4_q1     NUMERIC(8,4)  NOT NULL,
    total_ct_chng_q4_q1      NUMERIC(8,4)  NOT NULL,
    CONSTRAINT uq_card_period UNIQUE (card_id, period_month),
    CONSTRAINT chk_inactive CHECK (months_inactive_12_mon BETWEEN 0 AND 12),
    CONSTRAINT chk_contacts CHECK (contacts_count_12_mon BETWEEN 0 AND 20),
    CONSTRAINT chk_trans    CHECK (total_trans_amt >= 0 AND total_trans_ct >= 0),
    CONSTRAINT chk_chng     CHECK (total_amt_chng_q4_q1 >= 0
        AND total_ct_chng_q4_q1 >= 0)
);

CREATE INDEX idx_cards_client    ON cards (client_id);
CREATE INDEX idx_cards_category  ON cards (card_category_id);
CREATE INDEX idx_activity_card   ON card_activity (card_id);
CREATE INDEX idx_clients_income  ON clients (income_category_id);
