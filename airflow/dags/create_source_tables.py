from datetime import datetime, timedelta
from airflow import DAG
from airflow.decorators import task
import os
from airflow.models.param import Param
from PolygonAdapter import PolygonAdapter
from MarketTools.DateUtils import current_utc_timestamp
from MarketTools import calculate_md5_hash
from sqlalchemy import create_engine, Table, MetaData

default_args = {
    "owner": "Trackr",
    "depends_on_past": False,
    "start_date": datetime(2025, 1, 1),
    "email_on_failure": False,
    "email_on_retry": False,
    "retries": 1,
    "retry_delay": timedelta(minutes=5),
}

schema_name = "000_source"
polygon_daily_candles_table_name = "polygon__daily_candles"
polygon_tickers_table_name = "polygon__tickers"

connection_string = os.getenv("APP__DB__SQL_ALCHEMY_CONN")
if not connection_string:
    raise ValueError("Database connection string (APP__DB__SQL_ALCHEMY_CONN) is not set!")

with DAG(
        "Load_Source_Tables",
        dag_display_name="Load Source Tables",
        default_args=default_args,
        description="Load the source tables, creating them if they don't exist.",
        schedule=None,
        catchup=False,
        params={
            "LOAD_COB": Param(default=(datetime.now() - timedelta(days=1)).strftime("%Y%m%d"), type="string")
        },
        tags=["TRACKR"],
) as dag:
    @task(task_id="Start",
          doc="Start task.")
    def start() -> None:
        return

    @task(task_id="Init_Source_Schema",
          retries=0,
          doc="Create the Source Schema if it doesn't exist.")
    def create_db_source_schema() -> None:
        print("Starting task: Init_Source_Schema")
        engine = create_engine(connection_string)
        with engine.begin() as connection:
            print(f"Searching for schema: {schema_name}")
            res = connection.execute(
                f"""select * from information_schema.schemata s
                   where s.schema_name = '{schema_name}'"""
            ).fetchall()

            if len(res) == 0:
                print("No source schema found. Creating one.")
                connection.execute(
                    f'''create schema "{schema_name}"'''
                )
            if len(res) > 0:
                print("Source schema already exists. Skipping creation.")

        print("Finished task: Init_Source_Schema")

    @task(task_id="Polygon__Daily_Candles_Create",
          retries=0,
          doc="Create the Polygon Daily Candles table if it doesn't exist.")
    def create_polygon_daily_candles_tbl() -> None:
        engine = create_engine(connection_string)
        print(f"Creating table if not exist: {schema_name}.{polygon_daily_candles_table_name}")
        with engine.begin() as connection:
            connection.execute(
                f'''
                CREATE TABLE IF NOT EXISTS "{schema_name}"."{polygon_daily_candles_table_name}" (
                    "TICKER" VARCHAR,
                    "DATE_ID" INTEGER,
                    "HIGH" FLOAT,
                    "LOW" FLOAT,
                    "CLOSE" FLOAT,
                    "OPEN" FLOAT,
                    "VOLUME" FLOAT,
                    "VOLUME-WEIGHTED AVG PRICE" FLOAT,
                    "TRANSACTIONS" BIGINT,
                    "DWH_RECORD_HASH" VARCHAR,
                    "DWH_LOAD_TS" VARCHAR
                )
                '''
            )
        print("Finished task: Polygon_Daily_Candles")

    @task(task_id="Polygon__Tickers_Create",
          retries=0,
          doc="Create the Polygon Tickers table if it doesn't exist.")
    def create_polygon_tickers_tbl() -> None:
        print("Starting task: Polygon_Tickers")
        engine = create_engine(connection_string)
        print(f"Creating table if not exist: {schema_name}.{polygon_tickers_table_name}")
        with engine.begin() as connection:
            connection.execute(
                f'''
                CREATE TABLE IF NOT EXISTS "{schema_name}"."{polygon_tickers_table_name}" (
                    "TICKER" VARCHAR,
                    "DATE_ID" INTEGER,
                    "NAME" VARCHAR,
                    "TYPE" VARCHAR,
                    "PRIMARY_EXCHANGE" VARCHAR,
                    "LOCALE" VARCHAR,
                    "CIK" VARCHAR,
                    "CURRENCY" VARCHAR,
                    "ACTIVE" BOOLEAN,
                    "DWH_RECORD_HASH" VARCHAR,
                    "DWH_LOAD_TS" VARCHAR
                )
                '''
            )
        print("Finished task: Polygon_Tickers")


    @task(task_id="Polygon__Daily_Candles_Load",
          retries=0,
          doc="Load task.")
    def load_polygon_daily_candles_tbl(load_date: str) -> None:
        print("Starting task: Polygon__Daily_Candles_Load")
        print(f"Loading data for CoB: {load_date}")

        polygon = PolygonAdapter()
        df = polygon.get_grouped_dailies(int(load_date))
        df["DWH_RECORD_HASH"] = df.apply(lambda r: calculate_md5_hash(r), axis=1)
        df["DWH_LOAD_TS"] = current_utc_timestamp()
        print(f"Received data from Polygon: Rows - {df.shape[0]}")
        print(f"Received data from Polygon: Columns - {list(df.columns)}")

        engine = create_engine(connection_string)
        metadata = MetaData()
        metadata.reflect(bind=engine, schema=schema_name)
        candles_table = Table(polygon_daily_candles_table_name, metadata, schema=schema_name, autoload_with=engine)
        data_to_insert = df.to_dict(orient="records")
        with engine.begin() as connection:
            print(f"Truncating table: {schema_name}.{polygon_daily_candles_table_name}")
            connection.execute(f'TRUNCATE TABLE "{schema_name}"."{polygon_daily_candles_table_name}"')
            print(f"Inserting data into table: {schema_name}.{polygon_daily_candles_table_name}")
            connection.execute(candles_table.insert(), data_to_insert)

        print("Finished task: Polygon__Daily_Candles_Load")
        return

    @task(task_id="Polygon__Tickers_Load",
          doc="Load task.")
    def load_polygon_tickers_tbl(load_date: str) -> None:
        print("Starting task: Polygon__Tickers_Load")
        print(f"Loading data for CoB: {load_date}")

        polygon = PolygonAdapter()
        df = polygon.get_all_stock_tickers(int(load_date))
        df["DWH_RECORD_HASH"] = df.apply(lambda r: calculate_md5_hash(r), axis=1)
        df["DWH_LOAD_TS"] = current_utc_timestamp()
        df["DATE_ID"] = int(load_date)
        print(f"Received data from Polygon: Rows - {df.shape[0]}")
        print(f"Received data from Polygon: Columns - {list(df.columns)}")

        engine = create_engine(connection_string)
        metadata = MetaData()
        metadata.reflect(bind=engine, schema=schema_name)
        candles_table = Table(polygon_tickers_table_name, metadata, schema=schema_name, autoload_with=engine)
        data_to_insert = df.to_dict(orient="records")
        with engine.begin() as connection:
            print(f"Truncating table: {schema_name}.{polygon_tickers_table_name}")
            connection.execute(f'TRUNCATE TABLE "{schema_name}"."{polygon_tickers_table_name}"')
            print(f"Inserting data into table: {schema_name}.{polygon_tickers_table_name}")
            connection.execute(candles_table.insert(), data_to_insert)

        print("Finished task: Polygon__Tickers_Load")
        return



    start = start()
    create_db_source_schema = create_db_source_schema()
    create_polygon_daily_candles_tbl = create_polygon_daily_candles_tbl()
    create_polygon_tickers_tbl = create_polygon_tickers_tbl()
    load_polygon_daily_candles_tbl = load_polygon_daily_candles_tbl(load_date="{{ dag_run.conf.get('LOAD_COB', params.LOAD_COB) }}")
    load_polygon_tickers_tbl = load_polygon_tickers_tbl(load_date="{{ dag_run.conf.get('LOAD_COB', params.LOAD_COB) }}")

    start >> create_db_source_schema >> [create_polygon_daily_candles_tbl, create_polygon_tickers_tbl]
    create_polygon_daily_candles_tbl >> load_polygon_daily_candles_tbl
    create_polygon_tickers_tbl >> load_polygon_tickers_tbl
