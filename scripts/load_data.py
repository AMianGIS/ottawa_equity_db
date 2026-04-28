import os
import geopandas as gpd
from sqlalchemy import create_engine
from dotenv import load_dotenv

load_dotenv()

# Database connection
engine = create_engine(
    f"postgresql+psycopg2://{os.getenv('DB_USER')}:{os.getenv('DB_PASSWORD')}@{os.getenv('DB_HOST')}:{os.getenv('DB_PORT')}/{os.getenv('DB_NAME')}"
)

# Target CRS
TARGET_CRS = "EPSG:32618"


def load_neighbourhood_equity(engine):
    print("Loading Neighbourhood Equity Index...")
    gdf = gpd.read_file("../data/raw/nei/NEI_Geos_CT21_4326.shp")

    # Keep only relevant columns
    gdf = gdf[[
        'NEIName', 'NEIRank', 'NEIScore', 'Red_Green',
        'Pop21', 'Pop16', 'pChng16_21',
        'PopDensKm2', 'Ward', 'CHRC', 'geometry'
    ]]

    # Rename for clarity
    gdf = gdf.rename(columns={
        'NEIName': 'neighbourhood_name',
        'NEIRank': 'nei_rank',
        'NEIScore': 'nei_score',
        'Red_Green': 'equity_classification',
        'Pop21': 'population_2021',
        'Pop16': 'population_2016',
        'pChng16_21': 'population_change_pct',
        'PopDensKm2': 'population_density',
        'Ward': 'ward',
        'CHRC': 'health_centre'
    })

    # Reproject
    gdf = gdf.to_crs(TARGET_CRS)

    # Load to database
    gdf.to_postgis("neighbourhood_equity", engine, if_exists="replace", index=False)
    print(f"Loaded {len(gdf)} neighbourhoods successfully")


def load_parks(engine):
    print("Loading parks data...")
    gdf = gpd.read_file("../data/raw/parks/Ottawa_Parks_and_Greenspace.gpkg")

    # Reproject
    gdf = gdf.to_crs(TARGET_CRS)

    # Load to database
    gdf.to_postgis("parks", engine, if_exists="replace", index=False)
    print(f"Loaded {len(gdf)} parks successfully")


if __name__ == "__main__":
    print("Starting data load...")
    load_neighbourhood_equity(engine)
    load_parks(engine)
    print("All data loaded successfully.")