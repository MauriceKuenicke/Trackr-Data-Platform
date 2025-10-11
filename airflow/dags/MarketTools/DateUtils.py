import datetime
from datetime import timedelta
from dateutil.relativedelta import relativedelta
import numpy as np


def current_utc_timestamp() -> str:
    ts = datetime.datetime.now(datetime.UTC)
    formatted_ts = ts.strftime('%Y-%m-%dT%H:%M:%S')
    return formatted_ts


def unix_to_date_id(unix_timestamp_ms: int) -> str:
    unix_timestamp_s = unix_timestamp_ms / 1000
    utc_datetime = datetime.datetime.fromtimestamp(unix_timestamp_s, datetime.UTC)
    return utc_datetime.strftime("%Y%m%d")


def calc_past_business_date(inc_date: str, look_back_months: int = 6):
    """
    6 Months back by default.
    52-Weeks is roughly one year.
    """
    dt = datetime.datetime.strptime(inc_date, '%Y%m%d')
    past_date = dt - relativedelta(months=look_back_months)
    while past_date.weekday() > 4:  # Mon-Fri are 0-4
        past_date -= timedelta(days=1)
    return past_date.strftime('%Y%m%d')


def transform_dateid(dateid: str) -> str:
    date = datetime.datetime.strptime(dateid, "%Y%m%d")
    formatted_date = date.strftime("%Y-%m-%d")
    return formatted_date


def get_current_business_day() -> int:
    today = datetime.datetime.now().strftime("%Y%m%d")
    return get_previous_busdate(int(today))


def get_previous_busdate(date: int) -> int:
    t = datetime.datetime.strptime(str(date), '%Y%m%d')
    while t.weekday() > 4:  # Mon-Fri are 0-4
        t -= timedelta(days=1)
    return int(t.strftime('%Y%m%d'))


def date_id_isvalid(date_id: int):
    try:
        d = datetime.datetime.strptime(str(date_id), '%Y%m%d')
        if d.year < 2000:
            return False
        return True
    except ValueError:
        return False
