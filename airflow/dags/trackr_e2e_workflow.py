from datetime import datetime, timedelta

from airflow import DAG
from airflow.models.param import Param
from airflow.operators.trigger_dagrun import TriggerDagRunOperator


def default_args():
    return {
        "owner": "Trackr",
        "depends_on_past": False,
        "start_date": datetime(2025, 1, 1),
        "retries": 0,
    }


dag = DAG(
    dag_id="Trackr_E2E_Workflow",
    dag_display_name="Trackr End-to-End Workflow",
    default_args=default_args(),
    description="End-to-end workflow: Load source tables then run dbt pipeline.",
    schedule=None,
    catchup=False,
    tags=["TRACKR"],
    max_active_runs=1,  # ensure only one active run at a time
    concurrency=1,      # be conservative: only one task at a time within this DAG
    params={
        # Close-of-Business date in yyyymmdd format
        "COB_DATE": Param(default=(datetime.now() - timedelta(days=1)).strftime("%Y%m%d"), type="string")
    },
)

with dag:
    trigger_load_source = TriggerDagRunOperator(
        task_id="TRIGGER__Load_Source_Tables",
        trigger_dag_id="Load_Source_Tables",
        conf={
            # The child DAG reads this via dag_run.conf.get('LOAD_COB', params.LOAD_COB)
            "LOAD_COB": "{{ params.COB_DATE }}",
        },
        wait_for_completion=True,
        poke_interval=30,
        allowed_states=["success"],
        failed_states=["failed"],
    )

    trigger_dbt = TriggerDagRunOperator(
        task_id="TRIGGER__dbt_workflow",
        trigger_dag_id="dbt_workflow",
        wait_for_completion=True,
        poke_interval=30,
        allowed_states=["success"],
        failed_states=["failed"],
    )

    trigger_load_source >> trigger_dbt
