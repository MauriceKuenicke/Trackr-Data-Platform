from datetime import datetime, timedelta

from airflow import DAG
from airflow.decorators import task
from airflow.models.param import Param
from airflow.operators.trigger_dagrun import TriggerDagRunOperator


def _default_args():
    return {
        "owner": "Trackr",
        "depends_on_past": False,
        "start_date": datetime(2025, 1, 1),
        "retries": 0,
    }


dag = DAG(
    dag_id="Trackr_Historical_Loader",
    dag_display_name="Trackr Historical Loader",
    default_args=_default_args(),
    description=(
        "Triggers the Trackr E2E workflow sequentially for each CoB date "
        "in a provided inclusive date range."
    ),
    schedule=None,
    catchup=False,
    tags=["TRACKR"],
    max_active_runs=1,   # Only one active run of this DAG at a time
    concurrency=1,       # Ensure mapped triggers run one-at-a-time (sequential)
    params={
        # Close-of-Business start/end in yyyymmdd format
        "COB_START_DATE": Param(
            default=(datetime.now() - timedelta(days=10)).strftime("%Y%m%d"),
            type="string",
        ),
        "COB_END_DATE": Param(
            default=(datetime.now() - timedelta(days=1)).strftime("%Y%m%d"),
            type="string",
        ),
    },
)


with dag:
    @task(task_id="Generate_COB_Conf_List")
    def generate_cob_conf_list(start: str, end: str) -> list[dict]:
        """
        Build an inclusive list of {"COB_DATE": yyyymmdd} dicts between start and end.
        Ensures format is yyyymmdd. If start > end, swaps the range.
        """
        def parse_yyyymmdd(s: str) -> datetime:
            try:
                return datetime.strptime(s, "%Y%m%d")
            except Exception as e:
                raise ValueError(f"Invalid date format for '{s}'. Expected yyyymmdd.") from e

        dt_start = parse_yyyymmdd(start)
        dt_end = parse_yyyymmdd(end)

        if dt_start > dt_end:
            dt_start, dt_end = dt_end, dt_start

        # Build inclusive list (calendar days)
        days = (dt_end - dt_start).days
        cob_list: list[str] = [
            (dt_start + timedelta(days=i)).strftime("%Y%m%d") for i in range(days + 1)
        ]

        # Map to the TriggerDagRunOperator 'conf' structure
        return [{"COB_DATE": d} for d in cob_list]

    conf_list = generate_cob_conf_list(
        start="{{ params.COB_START_DATE }}",
        end="{{ params.COB_END_DATE }}",
    )

    # Dynamically trigger the E2E DAG sequentially for each date in the list.
    # The DAG-level 'concurrency=1' ensures only one mapped TI runs at a time.
    TriggerDagRunOperator.partial(
        task_id="TRIGGER__Trackr_E2E_for_each_COB",
        trigger_dag_id="Trackr_E2E_Workflow",
        wait_for_completion=True,
        poke_interval=30,
        allowed_states=["success", "failed"]
    ).expand(conf=conf_list)
