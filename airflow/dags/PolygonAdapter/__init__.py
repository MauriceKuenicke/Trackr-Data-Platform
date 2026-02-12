import pandas as pd
import requests
from typing import Optional
from MarketTools.DateUtils import unix_to_date_id, transform_dateid
import warnings
import time
import random
from requests import Response
import os



def generate_results_from_response(res: Response) -> (pd.DataFrame, str):
    c = res.json()
    n_url = c.get("next_url", None)
    results = c.get("results", None)
    d = pd.DataFrame(results, columns=['ticker', 'name', 'type', 'primary_exchange', 'locale', 'cik', 'currency_name', 'active'])
    return d, n_url


class PolygonAdapter:

    def __init__(self):
        self.__base_url = "https://api.polygon.io"
        self.__api_key = os.getenv("APP__API__POLYGON_KEY")
        self.__daily_candles_api_path = "/v2/aggs/ticker/{ticker}/range/1/day/{start}/{end}"
        self.__weekly_candles_api_path = "/v2/aggs/ticker/{ticker}/range/1/week/{start}/{end}"
        self.__ema_api_path = "/v1/indicators/ema/{ticker}"
        self.__sma_api_path = "/v1/indicators/sma/{ticker}"
        self.__open_close_api_path = "/v1/open-close/{ticker}/{date}"
        self.__fundamentals_api_path = "/vX/reference/financials"
        self.__ticker_api_path = "/v3/reference/tickers"
        self.__grouped_daylies = "/v2/aggs/grouped/locale/us/market/stocks/{date}"

    def get_grouped_dailies(self, date_id: int) -> pd.DataFrame:
        endpoint = self.__base_url + self.__grouped_daylies.format(date=transform_dateid(str(date_id)))
        response = requests.get(endpoint, params={
            "adjusted": True,
            "apiKey": self.__api_key
        })
        if response.status_code != 200:
            raise Exception(f"Something went wrong when trying to query the candle stick data. Status Code: {response.status_code}: {response.json()}")
        content = response.json()
        candles = content.get("results", None)
        df = pd.DataFrame(candles)
        if df.empty:
            return df
        df["DATE_ID"] = df["t"].apply(lambda x: unix_to_date_id(x))
        df = df.rename({"T": "TICKER"}, axis=1)
        df.columns = [x.upper() for x in df.columns]
        df = df[["TICKER", "DATE_ID", "H", "L", "C", "O", "V", "VW", "N"]]
        df.rename({
            "H": "HIGH",
            "L": "LOW",
            "C": "CLOSE",
            "O": "OPEN",
            "V": "VOLUME",
            "VW": "VOLUME-WEIGHTED AVG PRICE",
            "N": "TRANSACTIONS"
        }, axis=1, inplace=True)
        df = df.replace("NaN", None)
        df = df.replace({float("nan"): None})
        return df


    def get_all_stock_tickers(self, date_id: int) -> pd.DataFrame:
        endpoint = self.__base_url + self.__ticker_api_path
        ticker_df = pd.DataFrame(columns=['ticker', 'name', 'type', 'primary_exchange',
                                          'locale', 'cik', 'currency_name', 'active'])
        response = requests.get(endpoint, {
            "type": "CS",
            "market": "stocks",
            "date": transform_dateid(str(date_id)),
            "active": True,
            "limit": 1000,
            "apiKey": self.__api_key
        })
        df, next_url = generate_results_from_response(response)
        ticker_df = pd.concat([ticker_df, df], ignore_index=True, verify_integrity=True)
        req_cnt = 1

        while next_url and req_cnt < 100:
            response = requests.get(next_url, {
                "apiKey": self.__api_key
            })
            df, next_url = generate_results_from_response(response)
            ticker_df = pd.concat([ticker_df, df], ignore_index=True, verify_integrity=True)
            req_cnt += 1

        ticker_df = ticker_df.rename({"ticker": "TICKER", "name": "NAME", "type": "TYPE",
                                  "primary_exchange": "PRIMARY_EXCHANGE", "active": "ACTIVE",
                                  "currency_name": "CURRENCY", "cik": "CIK", "locale": "LOCALE"}, axis=1)
        return ticker_df

    def get_stock_price(self, ticker: str, date_id: int) -> pd.DataFrame:
        """
        If date_id is today, then this will return the latest available data (15min delay).
        :param ticker: Ticker Symbol.
        :param date_id: Date ID (YYYYMMDD).
        :return: Dataframe containing the stock prices.
        """
        endpoint = self.__base_url + self.__open_close_api_path.format(ticker=ticker,
                                                                       date=transform_dateid(str(date_id)))
        response = requests.get(endpoint, params={
            "adjusted": True,
            "apiKey": self.__api_key
        })
        if response.status_code != 200:
            raise Exception(f"Something went wrong when trying to query the stock price data. Status Code: {response.status_code}")

        content = response.json()
        df = pd.DataFrame(data=[content])
        df.columns = [x.upper() for x in df.columns]
        df["DATE_ID"] = date_id
        df["TICKER"] = ticker

        if "CLOSE" not in df.columns:
            df["CLOSE"] = None

        if "AFTERHOURS" not in df.columns:
            df["AFTERHOURS"] = None

        if "PREMARKET" not in df.columns:
            df["PREMARKET"] = None

        return df[["DATE_ID", "TICKER", "OPEN", "HIGH", "LOW", "VOLUME", "CLOSE", "PREMARKET", "AFTERHOURS"]]


    def get_annual_financials(self, ticker: str) -> Optional[pd.DataFrame]:
        time.sleep(random.random()/2)
        endpoint = self.__base_url + self.__fundamentals_api_path
        response = requests.get(endpoint, params={
            "ticker": ticker,
            "timeframe": "annual",
            "include_sources": False,
            "limit": 100,
            "apiKey": self.__api_key
        })
        if response.status_code != 200:
            raise Exception(f"Something went wrong when trying to query the annual filings. Status Code: {response.status_code}")

        content = response.json()["results"]
        if len(content) == 0:
            return None

        r = pd.DataFrame()
        for filing in content:
            fiscal_year = filing["fiscal_year"]
            income_stmnt = filing["financials"].get("income_statement", None)
            balance_sheet = filing["financials"].get("balance_sheet", None)

            if not income_stmnt or not balance_sheet:
                return None

            b_eps = round(income_stmnt["basic_earnings_per_share"]["value"], 2) if income_stmnt.get("basic_earnings_per_share", False) else None
            d_eps = round(income_stmnt["diluted_earnings_per_share"]["value"], 2) if income_stmnt.get("diluted_earnings_per_share", False) else None
            t_rev = round(income_stmnt["revenues"]["value"], 2) if income_stmnt.get("revenues", False) else None
            cogs = round(income_stmnt["cost_of_revenue"]["value"], 2) if income_stmnt.get("cost_of_revenue", False) else None
            gross_p = round(income_stmnt["gross_profit"]["value"], 2) if income_stmnt.get("gross_profit", False) else None
            net_inc = round(income_stmnt["net_income_loss"]["value"], 2) if income_stmnt.get("net_income_loss", False) else None
            op_inc = round(income_stmnt["operating_income_loss"]["value"], 2) if income_stmnt.get("operating_income_loss", False) else None
            equity = balance_sheet["equity"]["value"] if balance_sheet.get("equity", False) else None

            d = {
                "TICKER": ticker,
                "FISCAL_YEAR": fiscal_year,
                "BASIC_EPS": b_eps,
                "DILUTED_EPS": d_eps,
                "T_REVENUES": t_rev,
                "GROSS_PROFIT": gross_p,
                "COGS": cogs,
                "NET_INCOME": net_inc,
                "OPERATING_INCOME": op_inc,
                "EQUITY": equity
            }
            with warnings.catch_warnings():
                df = pd.DataFrame(data=[d])
                warnings.filterwarnings("ignore", category=FutureWarning)
                r = pd.concat([r, df], ignore_index=True)

        return r

    def get_quarterly_financials(self, ticker: str) -> Optional[pd.DataFrame]:
        endpoint = self.__base_url + self.__fundamentals_api_path
        response = requests.get(endpoint, params={
            "ticker": ticker,
            "timeframe": "quarterly",
            "include_sources": False,
            "limit": 100,
            "apiKey": self.__api_key
        })
        if response.status_code != 200:
            raise Exception(f"Something went wrong when trying to query the annual filings. Status Code: {response.status_code}")

        content = response.json()["results"]
        if len(content) == 0:
            return None

        r = pd.DataFrame()
        for filing in content:
            fiscal_year = filing["fiscal_year"]
            fiscal_period = filing["fiscal_period"]
            income_stmnt = filing["financials"].get("income_statement", None)
            balance_sheet = filing["financials"].get("balance_sheet", None)

            if not income_stmnt or not balance_sheet:
                return None

            b_eps = round(income_stmnt["basic_earnings_per_share"]["value"], 2) if income_stmnt.get("basic_earnings_per_share", False) else None
            d_eps = round(income_stmnt["diluted_earnings_per_share"]["value"], 2) if income_stmnt.get("diluted_earnings_per_share", False) else None
            t_rev = round(income_stmnt["revenues"]["value"], 2) if income_stmnt.get("revenues", False) else None
            cogs = round(income_stmnt["cost_of_revenue"]["value"], 2) if income_stmnt.get("cost_of_revenue", False) else None
            gross_p = round(income_stmnt["gross_profit"]["value"], 2) if income_stmnt.get("gross_profit", False) else None
            net_inc = round(income_stmnt["net_income_loss"]["value"], 2) if income_stmnt.get("net_income_loss", False) else None
            op_inc = round(income_stmnt["operating_income_loss"]["value"], 2) if income_stmnt.get("operating_income_loss", False) else None
            equity = balance_sheet["equity"]["value"] if balance_sheet.get("equity", False) else None

            d = {
                "TICKER": ticker,
                "FISCAL_YEAR": fiscal_year,
                "FISCAL_PERIOD": fiscal_period,
                "BASIC_EPS": b_eps,
                "DILUTED_EPS": d_eps,
                "T_REVENUES": t_rev,
                "GROSS_PROFIT": gross_p,
                "COGS": cogs,
                "NET_INCOME": net_inc,
                "OPERATING_INCOME": op_inc,
                "EQUITY": equity
            }
            with warnings.catch_warnings():
                df = pd.DataFrame(data=[d])
                warnings.filterwarnings("ignore", category=FutureWarning)
                r = pd.concat([r, df], ignore_index=True)
        return r
