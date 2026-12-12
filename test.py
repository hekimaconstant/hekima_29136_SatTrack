import pandas as pd

url = "https://celestrak.org"
df = pd.read_csv(url)
print(f"Loaded {len(df)} live active satellites")
print(df[['OBJECT_NAME', 'NORAD_CAT_ID', 'INCLINATION', 'PERIOD']].head())