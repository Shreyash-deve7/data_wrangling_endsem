# c5

from airflow import DAG
from airflow.operators.python import PythonOperator
from airflow.operators.bash import BashOperator
from airflow.timetables.interval import CronDataIntervalTimetable
from pendulum import datetime


def extract(**context):
    start = context["data_interval_start"]
    end = context["data_interval_end"]

    print(f"SQL: SELECT * FROM rides WHERE ride_date >= '{start}' AND ride_date < '{end}'")

    return {
        "rows": 120,
        "day": str(start.date())
    }


def transform(**context):
    data = context["ti"].xcom_pull(task_ids="extract")

    return {
        "rows": 5,
        "day": data["day"]
    }


with DAG(
    dag_id="rides_incremental_load",
    start_date=datetime(2026, 12, 1, tz="Asia/Kolkata"),
    end_date=datetime(2026, 12, 4, 23, 59, tz="Asia/Kolkata"),
    schedule=CronDataIntervalTimetable(
        "@daily",
        timezone="Asia/Kolkata"
    ),
    catchup=True
) as dag:

    extract_task = PythonOperator(
        task_id="extract",
        python_callable=extract
    )

    transform_task = PythonOperator(
        task_id="transform",
        python_callable=transform
    )

    load_task = BashOperator(
        task_id="load",
        bash_command="echo 'Loading {{ ti.xcom_pull(task_ids=\"transform\")[\"rows\"] }} rows for {{ ds }}'"
    )

    archive_task = BashOperator(
        task_id="archive",
        bash_command="echo 'Archiving after load'"
    )

    extract_task >> transform_task >> load_task >> archive_task

#  (i) Total DAG runs created: 3

# (ii) First run:
# - Data interval start: 1 December 2026, 00:00 IST.
# - Data interval end: 2 December 2026, 00:00 IST.
# - Actual run starts after the interval ends, on 2 December 2026 at 00:00 IST.
# (iii) XCom values are stored in the Airflow Metadata Database, in the xcom table.

# c6

from airflow import DAG
from airflow.operators.python import PythonOperator, BranchPythonOperator
from airflow.operators.bash import BashOperator
from airflow.utils.trigger_rule import TriggerRule
from pendulum import datetime


def check_quality():
    total = 500
    nulls = 10

    null_percent = round((nulls / total) * 100, 2)

    print(f"Null percentage: {null_percent}%")

    return null_percent


def decide(**context):
    null_percent = context["ti"].xcom_pull(
        task_ids="check_quality"
    )

    if null_percent > 5:
        return "send_alert"
    else:
        return ["load_warehouse", "refresh_cache"]


def publish():
    print("Data quality report published successfully!")


with DAG(
    dag_id="data_quality_gate",
    start_date=datetime(2026, 12, 11),
    schedule=None,
    catchup=False
) as dag:

    check = PythonOperator(
        task_id="check_quality",
        python_callable=check_quality
    )

    branch = BranchPythonOperator(
        task_id="decide",
        python_callable=decide
    )

    alert = BashOperator(
        task_id="send_alert",
        bash_command="echo 'Data quality alert!'"
    )

    warehouse = BashOperator(
        task_id="load_warehouse",
        bash_command="echo 'Loading warehouse'"
    )

    cache = BashOperator(
        task_id="refresh_cache",
        bash_command="echo 'Refreshing cache'"
    )

    report = PythonOperator(
        task_id="publish_report",
        python_callable=publish,
        trigger_rule=TriggerRule.NONE_FAILED_MIN_ONE_SUCCESS
    )

    check >> branch
    branch >> [alert, warehouse, cache]
    [alert, warehouse, cache] >> report


# 1)2%
# 2)Since 2% is less than 5%, the following tasks execute:
# - load_warehouse – Runs
# - refresh_cache – Runs
# - send_alert – Skipped
# - publish_report – Runs after both selected tasks succeed.
# 3)publish_report will be skipped because its trigger rule is NONE_FAILED_MIN_ONE_SUCCESS.

# This rule requires:
# - At least one upstream task to succeed.
# - No upstream task to fail.
# Since load_warehouse fails, the condition is not satisfied.