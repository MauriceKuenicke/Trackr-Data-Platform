from datetime import datetime

from airflow import DAG
from airflow.operators.bash import BashOperator


def default_args():
    return {
        "owner": "Trackr",
        "depends_on_past": False,
        "start_date": datetime(2025, 1, 1),
        "retries": 0,
    }


dag = DAG(
    dag_id="dbt_workflow",
    dag_display_name="Run dbt Workflow",
    default_args=default_args(),
    description="Orchestrate dbt run and dbt test against Postgres",
    schedule_interval=None,
    catchup=False,
    tags=["TRACKR"],
)

# Location where the dbt project is mounted inside Airflow containers (see compose.yaml)
DBT_PROJECT_DIR = "/opt/airflow/dbt"
DBT_PROFILES_DIR = f"{DBT_PROJECT_DIR}/profiles"

with dag:
    dbt_deps = BashOperator(
        task_id="DBT_DEPS",
        bash_command=f"cd {DBT_PROJECT_DIR} && dbt deps --profiles-dir {DBT_PROFILES_DIR}",
    )

    dbt_run = BashOperator(
        task_id="DBT_RUN",
        bash_command=f"cd {DBT_PROJECT_DIR} && dbt run --profiles-dir {DBT_PROFILES_DIR} --target dev",
    )

    dbt_test = BashOperator(
        task_id="DBT_TEST",
        bash_command=f"cd {DBT_PROJECT_DIR} && dbt test --profiles-dir {DBT_PROFILES_DIR} --target dev",
    )

    dbt_deps >> dbt_run >> dbt_test
