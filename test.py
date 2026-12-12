import pandas as pd

url = "https://celestrak.org/NORAD/elements/gp.php?GROUP=active&FORMAT=csv"
df = pd.read_csv(url)
print(f"Loaded {len(df)} live active satellites")
print(df.head())