import os
import pandas as pd
from sqlalchemy import create_engine
from urllib.parse import quote_plus

password = quote_plus(os.getenv("MYSQL_PASSWORD", "password"))
engine = create_engine(f"mysql+pymysql://root:{password}@localhost:3306/football_valuation")

tables = [
    "competitions",
    "clubs",
    "players",
    "games",
    "appearances",
    "player_valuations",
    "transfers"
]

for table in tables:
    csv_path = f"data/raw/{table}.csv"
    print(f"Loading {table}...")
    for i, chunk in enumerate(pd.read_csv(csv_path, chunksize=50000, low_memory=False)):
        mode = "replace" if i == 0 else "append"
        chunk.to_sql(name=table, con=engine, if_exists=mode, index=False)
        
    print(f"Done: {table}")
print("All 7 tables loaded successfully!")