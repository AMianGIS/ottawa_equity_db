# Ottawa Neighbourhood Equity & Park Access Database 🗺️

## Project Summary

This project builds a spatial PostgreSQL/PostGIS database integrating the Ottawa 
Neighbourhood Equity Index (NEI) with municipal park data to analyze the 
relationship between socioeconomic disadvantage and green space access across 
Ottawa's neighbourhoods.

The analysis identifies which neighbourhoods face compounded disadvantage, low equity scores AND limited park access using spatial SQL queries and 
PostGIS geoprocessing.

The database is loaded through a modular Python ETL pipeline to ensure 
reproducibility and is designed for direct integration with ArcGIS Pro and QGIS.

---

## Objective

To quantify and analyze:

- Neighbourhood equity scores and classifications across Ottawa
- Park counts and green space area per resident by neighbourhood
- Compounded disadvantage: low equity neighbourhoods with poor park access
- Ward-level patterns in equity and green space distribution

---
## Dashboard
A Power BI dashboard was built connecting directly to the PostgreSQL database

![Ottawa NEI Power BI Dashboard](data/outputs/NEI_Ottawa.png)
- **Map:** Neighbourhood equity scores and classifications plotted across Ottawa
- **Bar Chart:** Neighbourhoods by NEI score
- **Scatter Plot:** NEI score vs park access per capita by neighbourhood, 
  sized by population and colored by equity classification
- **Ward Summary Table:** Average equity score, total population, park count, 
  and park m² per person by municipal ward
- **KPI Cards:** Total population covered, city average NEI score
- **Slicer:** Filter all visuals by equity classification (Red / Yellow / Light Green/ Green)
## Key Findings
via a live data source connection, visualizing four key analytical outputs:

### Query 4: Low Equity Neighbourhoods with Poor Park Access

| Neighbourhood | NEI Score | Classification | Population | Parks | Park m² per Person |
|---|---|---|---|---|---|
| Vanier-Parkway-Kingsview Park | 55.5 | Red | 3,142 | 2 | 0.23 |
| Vanier-Montreal Rd | 52.7 | Red | 3,325 | 5 | 1.76 |
| Vanier-McArthur Ave | 46.1 | Red | 3,218 | 1 | 2.97 |
| Heron Gate | 39.1 | Red | 4,660 | 2 | 6.99 |
| Sandy Hill-Strathcona Heights | 37.4 | Red | 1,891 | 3 | 30.87 |

### Query 5: Ward Level Summary

| Ward | Neighbourhoods | Avg NEI Score | Population | Parks | Park m² per Person |
|---|---|---|---|---|---|
| Rideau-Vanier | 14 | 55.53 | 124,071 | 34 | 1.40 |
| Rideau-Rockcliffe | 9 | 58.98 | 142,124 | 35 | 3.30 |
| Gloucester-Southgate | 10 | 63.06 | 262,319 | 52 | 4.48 |
| Somerset | 11 | 66.38 | 87,154 | 19 | 1.16 |
| Knoxdale-Merivale | 11 | 67.64 | 269,857 | 58 | 7.29 |

**Rideau-Vanier is Ottawa's lowest equity ward and has the least park access 
at 1.40 m² per resident that is less than half the access of most other wards. 
Neighbourhoods like Vanier-Parkway-Kingsview Park have virtually no meaningful 
green space at 0.23 m² per person despite serving some of the city's most 
vulnerable populations.**

---

## Database Schema

### Tables

**neighbourhood_equity**
- `neighbourhood_name` — ONS neighbourhood name
- `nei_rank` — City-wide equity rank
- `nei_score` — Composite equity score (higher = better)
- `equity_classification` — Red / Yellow / Green classification
- `population_2021` — 2021 Census population
- `population_2016` — 2016 Census population
- `population_change_pct` — Population change 2016–2021
- `population_density` — Population per km²
- `ward` — Municipal ward
- `health_centre` — Serving community health centre
- `geometry` — MultiPolygon (EPSG:32618)

**parks**
- `PARK_ID` — Unique park identifier
- `NAME` — Park name
- `PARK_TYPE` — Park classification
- `PARK_CATEG` — Park category
- `WARD` — Municipal ward
- `ACCESSIBLE` — Accessibility designation
- `Shape_Area` — Park area
- `geometry` — MultiPolygon (EPSG:32618)

---

## Spatial Methodology

### 1. Data Preparation

- Loaded NEI Shapefile and Parks GeoPackage using GeoPandas
- Validated and reprojected all layers to EPSG:32618 (NAD83 / UTM Zone 18N)
- Standardized column names for clarity and consistency
- Loaded spatial tables into PostgreSQL using SQLAlchemy and GeoAlchemy2
- Created GIST spatial indexes on both geometry columns for query performance

### 2. ETL Pipeline

Python script `load_data.py` handles the full load workflow:

- Reads raw spatial files from `data/raw/`
- Reprojects to target CRS
- Pushes to PostgreSQL via `GeoDataFrame.to_postgis()`
- Replaces existing tables on each run for reproducibility

### 3. Spatial SQL Analysis

Five PostGIS queries answer progressively complex planning questions:

**Query 1** — Bottom 10 neighbourhoods by equity score
```sql
SELECT neighbourhood_name, nei_rank, nei_score, 
       equity_classification, population_2021, ward
FROM neighbourhood_equity
WHERE nei_score > 0
ORDER BY nei_score ASC
LIMIT 10;
```

**Query 2** — Park count per neighbourhood using spatial join
```sql
SELECT n.neighbourhood_name, n.nei_score,
       COUNT(p."PARK_ID") AS park_count
FROM neighbourhood_equity n
LEFT JOIN parks p ON ST_Within(p.geometry, n.geometry)
GROUP BY n.neighbourhood_name, n.nei_score
ORDER BY park_count ASC;
```

**Query 3** — Park area per capita by neighbourhood
```sql
SELECT n.neighbourhood_name,
       ROUND((SUM(ST_Area(p.geometry)) / 
       NULLIF(n.population_2021, 0))::numeric, 2) 
       AS park_sqm_per_person
FROM neighbourhood_equity n
LEFT JOIN parks p ON ST_Within(p.geometry, n.geometry)
GROUP BY n.neighbourhood_name, n.population_2021
ORDER BY park_sqm_per_person ASC;
```

**Query 4** — Compounded disadvantage: Red classification + low park access
```sql
SELECT n.neighbourhood_name, n.nei_score,
       n.equity_classification, n.population_2021,
       n.ward, n.health_centre,
       COUNT(p."PARK_ID") AS park_count,
       ROUND((SUM(ST_Area(p.geometry)) / 
       NULLIF(n.population_2021, 0))::numeric, 2) 
       AS park_sqm_per_person
FROM neighbourhood_equity n
LEFT JOIN parks p ON ST_Within(p.geometry, n.geometry)
WHERE n.equity_classification = 'Red'
GROUP BY n.neighbourhood_name, n.nei_score,
         n.equity_classification, n.population_2021,
         n.ward, n.health_centre
ORDER BY nei_score ASC;
```

**Query 5** — Ward level equity and green space summary
```sql
SELECT n.ward,
       COUNT(DISTINCT n.neighbourhood_name) AS neighbourhood_count,
       ROUND(AVG(n.nei_score)::numeric, 2) AS avg_nei_score,
       SUM(n.population_2021) AS total_population,
       COUNT(p."PARK_ID") AS total_parks,
       ROUND((SUM(ST_Area(p.geometry)) / 
       NULLIF(SUM(n.population_2021), 0))::numeric, 2) 
       AS park_sqm_per_person
FROM neighbourhood_equity n
LEFT JOIN parks p ON ST_Within(p.geometry, n.geometry)
GROUP BY n.ward
ORDER BY avg_nei_score ASC;
```

### 4. Performance Optimization

Spatial indexes created on both geometry columns to improve join performance:

```sql
CREATE INDEX idx_neighbourhood_equity_geom 
ON neighbourhood_equity USING GIST(geometry);

CREATE INDEX idx_parks_geom 
ON parks USING GIST(geometry);
```

---

## Requirements

- Python 3.11+
- PostgreSQL 14+ with PostGIS extension
- psycopg2-binary
- geopandas
- sqlalchemy
- geoalchemy2
- python-dotenv

Install dependencies with:

```bash
pip install -r requirements.txt
```