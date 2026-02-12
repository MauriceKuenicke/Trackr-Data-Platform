import hashlib
import pandas as pd


def calculate_md5_hash(row: pd.Series) -> str:
    concatenated_value = '<>'.join(row.fillna('__NULL__').astype(str).str.strip())
    result = hashlib.md5(concatenated_value.encode())
    return result.hexdigest()