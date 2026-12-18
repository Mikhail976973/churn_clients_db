# =====================================================================
# Файл:        03_etl_load.py
# Назначение: загрузка датасета BankChurners.csv в PostgreSQL
# Функции:     чтение CSV, проверка качества, нормализация, загрузка
# Автор:       Кушевский М. Ю., группа 251-671
# =====================================================================

import sys
from datetime import date
from decimal import Decimal

import pandas as pd
import psycopg2
from psycopg2.extras import execute_values


DB = {
    "host": "localhost",
    "port": 5432,
    "dbname": "churn_db",
    "user": "postgres",
    "password": "***",  # укажите свой пароль
}
CSV_PATH = "BankChurners.csv"
PERIOD = date(2026, 11, 1)  # месяц выгрузки

EDU = {
    "Graduate", "High School", "Uneducated", "College",
    "Post-Graduate", "Doctorate", "Unknown",
}
MARITAL = {"Married", "Single", "Divorced", "Unknown"}
ATTR = {"Attrited Customer", "Existing Customer"}


def fail(message):
    """Прерывает загрузку с понятным сообщением."""
    print("ОШИБКА: " + message)
    sys.exit(1)


def main():
    print("Шаг 1. Чтение файла", CSV_PATH)
    df = pd.read_csv(CSV_PATH)
    total = len(df)
    print(f"    строк: {total}, столбцов: {df.shape[1]}")

    # Два служебных столбца — результаты модели, в базу не переносятся
    naive = [c for c in df.columns if c.startswith("Naive_Bayes_Classifier")]
    df = df.drop(columns=naive)
    print(f"    исключено столбцов модели: {len(naive)}")

    print("Шаг 2. Проверка качества данных")
    needed = [
        "CLIENTNUM", "Attrition_Flag", "Customer_Age", "Gender",
        "Dependent_count", "Education_Level", "Marital_Status",
        "Income_Category", "Card_Category", "Months_on_book",
        "Total_Relationship_Count", "Months_Inactive_12_mon",
        "Contacts_Count_12_mon", "Credit_Limit",
        "Total_Revolving_Bal", "Total_Amt_Chng_Q4_Q1",
        "Total_Trans_Amt", "Total_Trans_Ct",
        "Total_Ct_Chng_Q4_Q1",
    ]
    missing = [c for c in needed if c not in df.columns]
    if missing:
        fail("в файле нет столбцов: " + ", ".join(missing))

    if not df["CLIENTNUM"].is_unique:
        fail("идентификатор клиента CLIENTNUM повторяется")
    if df[needed].isna().any().any():
        fail("в обязательных столбцах есть пропуски")

    if not df["Customer_Age"].between(18, 100).all():
        fail("возраст вне диапазона 18-100")
    if not df["Dependent_count"].between(0, 20).all():
        fail("число иждивенцев вне диапазона 0-20")
    if not df["Months_on_book"].between(0, 1000).all():
        fail("стаж в банке отрицательный")
    if not df["Total_Relationship_Count"].between(1, 10).all():
        fail("число продуктов вне диапазона 1-10")
    if not df["Months_Inactive_12_mon"].between(0, 12).all():
        fail("месяцев неактивности вне диапазона 0-12")
    if not df["Contacts_Count_12_mon"].between(0, 20).all():
        fail("обращений в банк вне диапазона 0-20")
    if not (df["Credit_Limit"] > 0).all():
        fail("кредитный лимит не положителен")
    if not (df["Total_Revolving_Bal"] >= 0).all():
        fail("задолженность отрицательна")
    if (df["Total_Revolving_Bal"] > df["Credit_Limit"]).any():
        fail("задолженность больше кредитного лимита")
    if not (df["Total_Trans_Amt"] >= 0).all() or not (df["Total_Trans_Ct"] >= 0).all():
        fail("отрицательные сумма или число операций")
    if not df["Gender"].isin({"M", "F"}).all():
        fail("недопустимое значение пола")
    if not df["Education_Level"].isin(EDU).all():
        fail("недопустимое значение образования")
    if not df["Marital_Status"].isin(MARITAL).all():
        fail("недопустимое семейное положение")
    if not df["Attrition_Flag"].isin(ATTR).all():
        fail("недопустимый статус клиента")
    print("    проверки пройдены")

    print("Шаг 3. Подключение к базе и чтение справочников")
    conn = psycopg2.connect(**DB)
    cur = conn.cursor()
    cur.execute(
        "SELECT income_category_id, category_name FROM income_categories"
    )
    income = dict((name, cid) for cid, name in cur.fetchall())
    cur.execute(
        "SELECT card_category_id, category_name FROM card_categories"
    )
    card = dict((name, cid) for cid, name in cur.fetchall())
    print(f"    доходных групп: {len(income)}, категорий карт: {len(card)}")

    unknown_income = set(df["Income_Category"]) - set(income)
    if unknown_income:
        fail("неизвестные доходные группы: " + str(unknown_income))
    unknown_card = set(df["Card_Category"]) - set(card)
    if unknown_card:
        fail("неизвестные категории карт: " + str(unknown_card))

    print("Шаг 4. Преобразование строк")
    clients_rows, cards_rows, activity_rows = [], [], []
    for row in df.itertuples(index=False):
        clients_rows.append((
            int(row.CLIENTNUM),
            int(row.Customer_Age),
            row.Gender,
            int(row.Dependent_count),
            row.Education_Level,
            row.Marital_Status,
            income[row.Income_Category],
            int(row.Months_on_book),
            int(row.Total_Relationship_Count),
            row.Attrition_Flag,
        ))
        cards_rows.append((
            int(row.CLIENTNUM),  # card_id = client_id
            int(row.CLIENTNUM),
            card[row.Card_Category],
            Decimal(str(row.Credit_Limit)),
            Decimal(str(row.Total_Revolving_Bal)),
        ))
        activity_rows.append((
            int(row.CLIENTNUM),
            PERIOD,
            int(row.Months_Inactive_12_mon),
            int(row.Contacts_Count_12_mon),
            Decimal(str(row.Total_Trans_Amt)),
            int(row.Total_Trans_Ct),
            Decimal(str(round(float(row.Total_Amt_Chng_Q4_Q1), 4))),
            Decimal(str(round(float(row.Total_Ct_Chng_Q4_Q1), 4))),
        ))
    print(
        f"    подготовлено: клиентов {len(clients_rows)}, "
        f"карт {len(cards_rows)}, активность {len(activity_rows)}"
    )

    print("Шаг 5. Загрузка в одной транзакции")
    try:
        cur.execute(
            "TRUNCATE card_activity, cards, clients RESTART IDENTITY CASCADE"
        )

        execute_values(
            cur,
            """
            INSERT INTO clients (
                client_id, age, gender, dependent_count,
                education_level, marital_status, income_category_id,
                months_on_book, total_relationship_count, attrition_flag
            ) VALUES %s
            """,
            clients_rows,
        )

        execute_values(
            cur,
            """
            INSERT INTO cards (
                card_id, client_id, card_category_id,
                credit_limit, total_revolving_bal
            )
            OVERRIDING SYSTEM VALUE
            VALUES %s
            """,
            cards_rows,
        )

        execute_values(
            cur,
            """
            INSERT INTO card_activity (
                card_id, period_month,
                months_inactive_12_mon, contacts_count_12_mon,
                total_trans_amt, total_trans_ct,
                total_amt_chng_q4_q1, total_ct_chng_q4_q1
            ) VALUES %s
            """,
            activity_rows,
        )

        conn.commit()
    except psycopg2.Error as error:
        conn.rollback()
        fail("загрузка отменена, изменения откатаны: " + str(error).strip())

    print("Шаг 6. Контроль результата")
    for table in (
        "income_categories",
        "card_categories",
        "clients",
        "cards",
        "card_activity",
    ):
        cur.execute(f"SELECT COUNT(*) FROM {table}")
        print(f"    {table:18} {cur.fetchone()[0]:>6}")

    cur.close()
    conn.close()
    print("Загрузка завершена успешно")


if __name__ == "__main__":
    main()
