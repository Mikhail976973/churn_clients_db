# База данных для анализа оттока клиентов кредитных карт

Учебный проект по дисциплине «Базы данных» (Московский политехнический университет, 2026).

## О проекте

Спроектирована и реализована база данных для анализа оттока клиентов банка по кредитным картам:

- **Источник данных** — [BankChurners.csv](https://www.kaggle.com/datasets/sakshigoyal7/credit-card-customers) (Kaggle), 10 127 клиентов
- **СУБД** — PostgreSQL 18
- **ETL** — Python (pandas + psycopg2)
- 5 таблиц в 3НФ, ограничения целостности, триггеры, функции, процедуры, ролевая модель доступа

## Структура

| Файл | Назначение |
|------|------------|
| `01_schema.sql` | Создание схемы (таблицы, ключи, CHECK, индексы) |
| `02_seed.sql` | Заполнение справочников |
| `03_etl_load.py` | Загрузка и нормализация датасета |
| `04_triggers.sql` | 3 триггера (лимит, каскад, защита удаления) |
| `05_functions.sql` | Балл риска оттока + сводка по категориям карт |
| `06_procedures.sql` | Изменение лимита + пакетная корректировка |
| `07_roles.sql` | Роли: admin, analyst, client_mgr, auditor |
| `08_security_tests.sql` | Ролевое тестирование доступа |
| `backup.ps1` | Резервное копирование |

## Быстрый старт

```bash
# 1. Создать БД
createdb -U postgres churn_db

# 2. Схема и справочники
psql -U postgres -d churn_db -f 01_schema.sql
psql -U postgres -d churn_db -f 02_seed.sql

# 3. Загрузка данных (положите BankChurners.csv рядом со скриптом)
#    Укажите пароль в 03_etl_load.py
python 03_etl_load.py

# 4. Триггеры, функции, процедуры, роли
psql -U postgres -d churn_db -f 04_triggers.sql
psql -U postgres -d churn_db -f 05_functions.sql
psql -U postgres -d churn_db -f 06_procedures.sql
psql -U postgres -d churn_db -f 07_roles.sql
```

## Примеры

```sql
-- Балл риска оттока клиента
SELECT fn_churn_risk_score(768805383);

-- Сводка по категориям карт
SELECT * FROM fn_churn_stats(NULL);
```

## Схема

```
income_categories ──< clients ──< cards >── card_categories
                                 │
                                 └──< card_activity
```

## Автор

Кушевский Михаил Юрьевич · группа 251-671 · 2026
