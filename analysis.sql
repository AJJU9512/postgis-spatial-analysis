-- ============================================================================
-- PostGIS Spatial Analysis Demo
-- Author: Ajay Kumar Tirumali
--
-- Scenario:
--   A fictional regional service network in Maryland. The script creates
--   facilities, service-area polygons, and demand points; loads synthetic
--   sample data; creates spatial indexes; and runs coverage, nearest-facility,
--   points-in-polygon, and distance analysis queries.
--
-- Notes:
--   * This is a personal demo using synthetic data, not employer data.
--   * Coordinates are longitude/latitude in EPSG:4326.
--   * Geography casts are used where distance or area should be measured
--     on the spheroid and returned in meters or square meters.
-- ============================================================================

-- Enable PostGIS in the current database if it is not already enabled.
CREATE EXTENSION IF NOT EXISTS postgis;

-- Make the demo repeatable by removing prior demo tables.
DROP TABLE IF EXISTS demand_points CASCADE;
DROP TABLE IF EXISTS facilities CASCADE;
DROP TABLE IF EXISTS service_areas CASCADE;

-- ----------------------------------------------------------------------------
-- Schema
-- ----------------------------------------------------------------------------

CREATE TABLE facilities (
    facility_id   INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    facility_name TEXT NOT NULL,
    facility_type TEXT NOT NULL,
    city          TEXT NOT NULL,
    geom          GEOMETRY(Point, 4326) NOT NULL
);

CREATE TABLE service_areas (
    service_area_id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    area_name       TEXT NOT NULL,
    region          TEXT NOT NULL,
    geom            GEOMETRY(Polygon, 4326) NOT NULL
);

CREATE TABLE demand_points (
    demand_id   INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    demand_name TEXT NOT NULL,
    population  INTEGER NOT NULL CHECK (population >= 0),
    geom        GEOMETRY(Point, 4326) NOT NULL
);

-- ----------------------------------------------------------------------------
-- Synthetic sample data
-- ----------------------------------------------------------------------------

INSERT INTO facilities (facility_name, facility_type, city, geom) VALUES
    ('Baltimore Central Service Center', 'service_center', 'Baltimore',
        ST_SetSRID(ST_MakePoint(-76.6122, 39.2904), 4326)),
    ('Annapolis Service Center', 'service_center', 'Annapolis',
        ST_SetSRID(ST_MakePoint(-76.5010, 38.9784), 4326)),
    ('Frederick Service Center', 'service_center', 'Frederick',
        ST_SetSRID(ST_MakePoint(-77.4105, 39.4143), 4326)),
    ('Salisbury Service Center', 'service_center', 'Salisbury',
        ST_SetSRID(ST_MakePoint(-75.5994, 38.3607), 4326)),
    ('Hagerstown Mobile Support Point', 'mobile_support', 'Hagerstown',
        ST_SetSRID(ST_MakePoint(-77.7200, 39.6418), 4326)),
    ('Ocean City Seasonal Support Point', 'seasonal_support', 'Ocean City',
        ST_SetSRID(ST_MakePoint(-75.0849, 38.3365), 4326));

-- Simple rectangular service areas are used to keep the demo self-contained.
-- Production service areas would normally come from authoritative boundaries
-- or a network-based service-area analysis.
INSERT INTO service_areas (area_name, region, geom) VALUES
    ('Baltimore Metro Service Area', 'Central Maryland',
        ST_GeomFromText(
            'POLYGON ((-76.85 39.12, -76.35 39.12, -76.35 39.48, -76.85 39.48, -76.85 39.12))',
            4326
        )),
    ('Annapolis Service Area', 'Central Maryland',
        ST_GeomFromText(
            'POLYGON ((-76.75 38.82, -76.30 38.82, -76.30 39.12, -76.75 39.12, -76.75 38.82))',
            4326
        )),
    ('Frederick Service Area', 'Western Maryland',
        ST_GeomFromText(
            'POLYGON ((-77.65 39.25, -77.15 39.25, -77.15 39.60, -77.65 39.60, -77.65 39.25))',
            4326
        )),
    ('Lower Eastern Shore Service Area', 'Eastern Shore',
        ST_GeomFromText(
            'POLYGON ((-75.85 38.05, -75.35 38.05, -75.35 38.60, -75.85 38.60, -75.85 38.05))',
            4326
        ));

INSERT INTO demand_points (demand_name, population, geom) VALUES
    ('Downtown Baltimore Demand', 12500,
        ST_SetSRID(ST_MakePoint(-76.6200, 39.2950), 4326)),
    ('Towson Demand', 8200,
        ST_SetSRID(ST_MakePoint(-76.6019, 39.4015), 4326)),
    ('Annapolis Demand', 6400,
        ST_SetSRID(ST_MakePoint(-76.4922, 38.9784), 4326)),
    ('Bowie Demand', 5900,
        ST_SetSRID(ST_MakePoint(-76.7791, 38.9429), 4326)),
    ('Frederick Demand', 7100,
        ST_SetSRID(ST_MakePoint(-77.4105, 39.4143), 4326)),
    ('Hagerstown Demand', 4800,
        ST_SetSRID(ST_MakePoint(-77.7200, 39.6418), 4326)),
    ('Salisbury Demand', 5300,
        ST_SetSRID(ST_MakePoint(-75.5994, 38.3607), 4326)),
    ('Ocean City Demand', 3900,
        ST_SetSRID(ST_MakePoint(-75.0849, 38.3365), 4326)),
    ('Cumberland Demand', 3100,
        ST_SetSRID(ST_MakePoint(-78.7625, 39.6528), 4326));

-- ----------------------------------------------------------------------------
-- Spatial indexes
-- GiST indexes support bounding-box filtering for spatial joins, containment,
-- distance searches, and KNN ordering.
-- ----------------------------------------------------------------------------

CREATE INDEX facilities_geom_gist_idx
    ON facilities USING GIST (geom);

CREATE INDEX service_areas_geom_gist_idx
    ON service_areas USING GIST (geom);

CREATE INDEX demand_points_geom_gist_idx
    ON demand_points USING GIST (geom);

-- Refresh planner statistics after loading the sample data.
ANALYZE facilities;
ANALYZE service_areas;
ANALYZE demand_points;

-- ============================================================================
-- Query 1: Dataset inventory
-- Confirm the number of records loaded into each demo table.
-- ============================================================================

SELECT 'facilities' AS table_name, COUNT(*) AS record_count FROM facilities
UNION ALL
SELECT 'service_areas', COUNT(*) FROM service_areas
UNION ALL
SELECT 'demand_points', COUNT(*) FROM demand_points
ORDER BY table_name;

-- ============================================================================
-- Query 2: Fifteen-kilometer facility coverage buffers
-- ST_Buffer on geography creates a buffer measured in meters. The result is
-- cast back to geometry so it can be viewed in GIS software.
-- ============================================================================

SELECT
    f.facility_name,
    f.city,
    15 AS buffer_distance_km,
    ST_Buffer(f.geom::geography, 15000)::geometry AS coverage_buffer
FROM facilities AS f
ORDER BY f.facility_name;

-- ============================================================================
-- Query 3: Demand points covered within fifteen kilometers of a facility
-- ST_DWithin on geography uses meters and can use the spatial index.
-- ============================================================================

SELECT
    d.demand_name,
    d.population,
    COUNT(DISTINCT f.facility_id) AS facilities_within_15_km,
    STRING_AGG(DISTINCT f.facility_name, '; ' ORDER BY f.facility_name) AS covering_facilities
FROM demand_points AS d
LEFT JOIN facilities AS f
    ON ST_DWithin(d.geom::geography, f.geom::geography, 15000)
GROUP BY d.demand_id, d.demand_name, d.population
ORDER BY facilities_within_15_km DESC, d.population DESC;

-- ============================================================================
-- Query 4: Demand points with no facility within fifteen kilometers
-- These are candidate locations for additional coverage review.
-- ============================================================================

SELECT
    d.demand_name,
    d.population,
    ST_AsText(d.geom) AS demand_location_wkt
FROM demand_points AS d
WHERE NOT EXISTS (
    SELECT 1
    FROM facilities AS f
    WHERE ST_DWithin(d.geom::geography, f.geom::geography, 15000)
)
ORDER BY d.population DESC;

-- ============================================================================
-- Query 5: Nearest facility for each demand point using the KNN operator
-- The <-> operator orders geometries by distance and works with a GiST index.
-- A LATERAL join returns the single nearest facility for each demand point.
-- ST_Distance on geography then reports the geodesic distance in meters.
-- ============================================================================

SELECT
    d.demand_name,
    d.population,
    nearest.facility_name AS nearest_facility,
    nearest.city AS nearest_facility_city,
    ROUND(ST_Distance(d.geom::geography, nearest.geom::geography)) AS distance_meters,
    ROUND((ST_Distance(d.geom::geography, nearest.geom::geography) / 1000.0)::numeric, 2)
        AS distance_km
FROM demand_points AS d
CROSS JOIN LATERAL (
    SELECT
        f.facility_name,
        f.city,
        f.geom
    FROM facilities AS f
    ORDER BY f.geom <-> d.geom
    LIMIT 1
) AS nearest
ORDER BY distance_meters DESC;

-- ============================================================================
-- Query 6: Points-in-polygon counts by service area
-- Count facilities and demand points inside each service-area polygon, and
-- sum the synthetic demand population. ST_Within tests point containment.
-- Separate aggregate subqueries prevent row multiplication when counting two
-- different point tables against the same polygons.
-- ============================================================================

WITH facility_counts AS (
    SELECT
        s.service_area_id,
        COUNT(f.facility_id) AS facility_count
    FROM service_areas AS s
    LEFT JOIN facilities AS f
        ON ST_Within(f.geom, s.geom)
    GROUP BY s.service_area_id
),
demand_counts AS (
    SELECT
        s.service_area_id,
        COUNT(d.demand_id) AS demand_point_count,
        COALESCE(SUM(d.population), 0) AS demand_population
    FROM service_areas AS s
    LEFT JOIN demand_points AS d
        ON ST_Within(d.geom, s.geom)
    GROUP BY s.service_area_id
)
SELECT
    s.area_name,
    s.region,
    fc.facility_count,
    dc.demand_point_count,
    dc.demand_population
FROM service_areas AS s
JOIN facility_counts AS fc
    ON fc.service_area_id = s.service_area_id
JOIN demand_counts AS dc
    ON dc.service_area_id = s.service_area_id
ORDER BY s.area_name;

-- ============================================================================
-- Query 7: Facilities outside every defined service area
-- This can reveal boundary gaps, seasonal locations, or data that needs a
-- service-area assignment.
-- ============================================================================

SELECT
    f.facility_name,
    f.facility_type,
    f.city,
    ST_AsText(f.geom) AS facility_location_wkt
FROM facilities AS f
WHERE NOT EXISTS (
    SELECT 1
    FROM service_areas AS s
    WHERE ST_Within(f.geom, s.geom)
)
ORDER BY f.facility_name;

-- ============================================================================
-- Query 8: Service-area size using geography
-- ST_Area on geography returns square meters; divide by 1,000,000 for
-- square kilometers.
-- ============================================================================

SELECT
    s.area_name,
    s.region,
    ROUND((ST_Area(s.geom::geography) / 1000000.0)::numeric, 2) AS area_sq_km
FROM service_areas AS s
ORDER BY area_sq_km DESC;

-- ============================================================================
-- Query 9: Pairwise distance from each demand point to every facility
-- This is useful for ranking alternatives or exporting a distance matrix.
-- For large datasets, prefer the KNN nearest-neighbor pattern in Query 5 or
-- add a distance threshold with ST_DWithin.
-- ============================================================================

SELECT
    d.demand_name,
    f.facility_name,
    f.city,
    ROUND((ST_Distance(d.geom::geography, f.geom::geography) / 1000.0)::numeric, 2)
        AS distance_km
FROM demand_points AS d
CROSS JOIN facilities AS f
ORDER BY d.demand_name, distance_km;
