{% docs __overview__ %}
# Trackr - Trading Mini-Data-Platform

This project provides a minimal Docker Compose setup that combines Apache Airflow and dbt to
orchestrate dbt workflows targeting a ClickHouse database to gather and analyze trading data.


## Architecture overview
Trackr is a local analytics stack composed of:
- Apache Airflow orchestrating dbt and data loading tasks
- ClickHouse (application-db) as the analytics warehouse and dbt target
- dbt (ClickHouse adapter) for modeling, tests, and docs

General data flow:
1. Raw source tables are ingested into schema `000_source` from Polygon.io API.
2. Clean models (`010_clean`) historize, type-cast, and deduplicate source data using ReplacingMergeTree.
3. History models (`*_hist`) track revisions per ticker+date_id with bi-temporal validity windows.
4. Access-layer models (`030_access`) expose dimensions, facts, and technical indicators (SMA/EMA).
5. Docs are generated locally.

### Architecture diagram
```mermaid
flowchart LR
    P[Polygon.io] -->|Raw market data| A[Apache Airflow]
    A -->|Load raw tables| CH[(ClickHouse)]
    A -->|Trigger dbt runs| DBT[dbt]
    DBT -->|Build models| CH
```

## Environment variables
These are read by Docker Compose:
- APP_DB_USER: database user for the application ClickHouse (dbt target)
- APP_DB_PASSWORD: password for the application ClickHouse
- APP_DB_NAME: database name for the application ClickHouse
- POLYGON_API_KEY: Polygon API key for the `polygon` source

## Dev Setup
Create `.env` from the template and set values:
```
cp .env.template .env
# then edit .env
APP_DB_USER=your_user
APP_DB_PASSWORD=your_password
APP_DB_NAME=trackr
```

### Running the stack

Build images and start services:

```
docker compose up
```

Common operations:
- View logs: `docker compose logs -f`
- Stop services: `docker compose down`
- Rebuild containers: `docker compose build --no-cache && docker compose up -d`
- Restart a single service: `docker compose restart airflow-worker`

The initial admin credentials for Airflow are:
- Username: admin
- Password: admin

Access the services:
- Airflow Web UI: http://localhost:8080
- Application ClickHouse (dbt target): localhost:8123 (HTTP), localhost:9000 (native) (inside network: `application-db:8123`)

How to run dbt locally:
Start an interactive shell in the airflow container:
```
docker exec -it airflow-trackr /bin/bash
```
Run your dbt command inside:
```
dbt debug
```

Leave the container:
```
exit
```

## Update dbt docs locally
(Needs to have a local database instance running)
### Windows
```
sh .\scripts\update_dbt_docs.sh
```

## Notes

- This is a skeleton meant for local development and demonstration. Harden credentials and secrets for any non-local use.
{% enddocs %}
