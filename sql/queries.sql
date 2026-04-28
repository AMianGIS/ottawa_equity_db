-- ================================================
-- Ottawa Neighbourhood Equity & Park Access Analysis
-- ================================================

-- Query 1: Bottom 10 neighbourhoods by equity score
-- Identifies the most disadvantaged neighbourhoods in Ottawa
SELECT
    neighbourhood_name,
    nei_rank,
    nei_score,
    equity_classification,
    population_2021,
    ward
FROM neighbourhood_equity
WHERE nei_score > 0
ORDER BY nei_score ASC
LIMIT 10;


-- Query 2: Park count per neighbourhood
-- Counts how many parks fall within each neighbourhood boundary
SELECT
    n.neighbourhood_name,
    n.nei_score,
    n.equity_classification,
    COUNT(p."PARK_ID") AS park_count,
    n.population_2021
FROM neighbourhood_equity n
LEFT JOIN parks p
    ON ST_Within(p.geometry, n.geometry)
GROUP BY
    n.neighbourhood_name,
    n.nei_score,
    n.equity_classification,
    n.population_2021
ORDER BY park_count ASC;


-- Query 3: Park area per capita by neighbourhood
-- Measures how much green space each resident has access to
SELECT
    n.neighbourhood_name,
    n.nei_score,
    n.equity_classification,
    n.population_2021,
    ROUND(SUM(ST_Area(p.geometry))::numeric, 2) AS total_park_area_sqm,
    ROUND(
        (SUM(ST_Area(p.geometry)) / NULLIF(n.population_2021, 0))::numeric, 2
    ) AS park_sqm_per_person
FROM neighbourhood_equity n
LEFT JOIN parks p
    ON ST_Within(p.geometry, n.geometry)
GROUP BY
    n.neighbourhood_name,
    n.nei_score,
    n.equity_classification,
    n.population_2021
ORDER BY park_sqm_per_person ASC;


-- Query 4: Low equity neighbourhoods with poor park access
-- Where residents are both socioeconomically disadvantaged AND have limited green space access
SELECT
    n.neighbourhood_name,
    n.nei_score,
    n.equity_classification,
    n.population_2021,
    n.ward,
    n.health_centre,
    COUNT(p."PARK_ID") AS park_count,
    ROUND(
        (SUM(ST_Area(p.geometry)) / NULLIF(n.population_2021, 0))::numeric, 2
    ) AS park_sqm_per_person
FROM neighbourhood_equity n
LEFT JOIN parks p
    ON ST_Within(p.geometry, n.geometry)
WHERE n.equity_classification = 'Red'
GROUP BY
    n.neighbourhood_name,
    n.nei_score,
    n.equity_classification,
    n.population_2021,
    n.ward,
    n.health_centre
ORDER BY nei_score ASC;


-- Query 5: Ward level summary
-- Aggregates equity and park access at the ward level
SELECT
    n.ward,
    COUNT(DISTINCT n.neighbourhood_name) AS neighbourhood_count,
    ROUND(AVG(n.nei_score)::numeric, 2) AS avg_nei_score,
    SUM(n.population_2021) AS total_population,
    COUNT(p."PARK_ID") AS total_parks,
    ROUND(
        (SUM(ST_Area(p.geometry)) / NULLIF(SUM(n.population_2021), 0))::numeric, 2
    ) AS park_sqm_per_person
FROM neighbourhood_equity n
LEFT JOIN parks p
    ON ST_Within(p.geometry, n.geometry)
GROUP BY n.ward
ORDER BY avg_nei_score ASC;