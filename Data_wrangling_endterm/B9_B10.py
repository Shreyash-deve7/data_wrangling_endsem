# B9 1)
from airflow.decorators import dag, task
from pendulum import datetime


@dag(
    dag_id="bash_jinja_dag",
    start_date=datetime(2026, 12, 3),
    schedule=None,
    catchup=False
)
def bash_jinja_dag():

    @task.bash
    def process_date():
        return 'echo "Processing {{ ds }} {{ data_interval_start }} to {{ data_interval_end }}"'

    process_date()


bash_jinja_dag()

# 2){{ ds }} = 2026-12-03
# 3)Python f-strings interpret curly braces as Python expressions. This can interfere with Jinja template expressions such as {{ ds }}. Therefore, use a normal string instead of an f-string.

# B10)
from airflow.decorators import dag, task
from airflow.timetables.trigger import (
    CronTriggerTimetable,
    DeltaTriggerTimetable
)
from pendulum import datetime, duration

START = datetime(2026, 12, 9, 0, 0, tz="Asia/Kolkata")
END = datetime(2026, 12, 15, 23, 59, tz="Asia/Kolkata")


@dag(
    dag_id="weekday_cron_dag",
    start_date=START,
    end_date=END,
    schedule=CronTriggerTimetable(
        "30 18 * * MON-FRI",
        timezone="Asia/Kolkata"
    ),
    catchup=True
)
def weekday_cron_dag():

    @task
    def task1():
        print("Weekday task")

    task1()


@dag(
    dag_id="weekend_cron_dag",
    start_date=START,
    end_date=END,
    schedule=CronTriggerTimetable(
        "0 */6 * * SAT,SUN",
        timezone="Asia/Kolkata"
    ),
    catchup=True
)
def weekend_cron_dag():

    @task
    def task1():
        print("Weekend task")

    task1()


@dag(
    dag_id="daily_delta_dag",
    start_date=START,
    end_date=END,
    schedule=DeltaTriggerTimetable(duration(days=1)),
    catchup=True
)
def daily_delta_dag():

    @task
    def task1():
        print("Daily task")

    task1()


weekday_cron_dag()
weekend_cron_dag()
daily_delta_dag()