# PostGIS Spatial Analysis

A personal demo project by **Ajay Kumar Tirumali** showing practical spatial SQL with **PostgreSQL and PostGIS**. The script creates a small fictional service network in Maryland, loads synthetic data, builds spatial indexes, and runs coverage and proximity analysis queries.

No employer or production data is used.

## Scenario

A regional service organization wants to understand:

- Which demand locations are within 15 kilometers of a facility?
- Which demand locations have no nearby facility?
- What is the nearest facility for each demand point?
- How many facilities and demand points fall inside each service area?
- Which facilities fall outside every defined service area?
- How large is each service area?
- What are the distances from every demand point to every facility?

The sample service areas are simple rectangles so the project is fully self-contained. In a production GIS workflow, service areas might come from authoritative boundaries, drive-time analysis, or network analysis instead.

## Schema

```text
facilities
├── facility_id    INTEGER, primary key
├── facility_name  TEXT
├── facility_type  TEXT
├── city           TEXT
└── geom           GEOMETRY(Point, 4326)

service_areas
├── service_area_id  INTEGER, primary key
├── area_name        TEXT
├── region           TEXT
└── geom             GEOMETRY(Polygon, 4326)

demand_points
├── demand_id    INTEGER, primary key
├── demand_name  TEXT
├── population   INTEGER
└── geom         GEOMETRY(Point, 4326)
```

All geometries use longitude/latitude coordinates in **EPSG:4326**. Each geometry column has a GiST spatial index.

## Queries explained

### 1. Dataset inventory

Counts records in `facilities`, `service_areas`, and `demand_points` to confirm that the sample data loaded correctly.

### 2. Fifteen-kilometer facility coverage buffers

Uses `ST_Buffer` with a geography cast so the buffer distance is measured in meters. The resulting buffer is cast back to geometry for use in GIS software.

### 3. Demand points covered within fifteen kilometers

Uses `ST_DWithin` on geography to find facilities within 15,000 meters of each demand point. Results include the number and names of covering facilities.

### 4. Demand points with no nearby facility

Uses `NOT EXISTS` with `ST_DWithin` to identify demand points that have no facility within 15 kilometers. These locations would be candidates for coverage review.

### 5. Nearest facility using the KNN operator

Uses a `LATERAL` join and the PostGIS KNN distance operator, `<->`, to return the single nearest facility for each demand point. `ST_Distance` on geography reports geodesic distance in meters and kilometers.

### 6. Points-in-polygon counts by service area

Uses `ST_Within` to count facilities and demand points inside each service-area polygon and sum the synthetic demand population. Separate aggregate subqueries prevent row multiplication when counting two point tables.

### 7. Facilities outside every service area

Uses `NOT EXISTS` with `ST_Within` to find facilities that do not fall inside any defined service-area polygon.

### 8. Service-area size

Uses `ST_Area` on geography to calculate area in square meters, then converts the result to square kilometers.

### 9. Pairwise demand-to-facility distances

Uses a cross join and `ST_Distance` on geography to produce a distance matrix from every demand point to every facility. The README and SQL comments note that the KNN pattern or a distance threshold is preferable for large datasets.

## How to run

### Requirements

- PostgreSQL
- PostGIS extension available in the database
- `psql`, pgAdmin, DBeaver, or another PostgreSQL client

### Run with psql

Create or select a database, then run:

```bash
psql -d your_database_name -f analysis.sql
```

If your PostgreSQL server requires connection options:

```bash
psql -h localhost -U your_username -d your_database_name -f analysis.sql
```

The script begins with:

```sql
CREATE EXTENSION IF NOT EXISTS postgis;
```

It then drops and recreates the three demo tables, so it can be run repeatedly in a development database. Do not run it unchanged in a database where tables named `facilities`, `service_areas`, or `demand_points` contain data you need to keep.

### Run in a SQL client

Open `analysis.sql` in pgAdmin, DBeaver, or a similar client connected to a PostgreSQL database with PostGIS available, then execute the full script. Query results will appear for the inventory and each analysis query.

## Key PostGIS concepts demonstrated

- Geometry columns with explicit type and SRID constraints
- `ST_SetSRID` and `ST_MakePoint` for point creation
- `ST_GeomFromText` for polygon creation from WKT
- GiST spatial indexes
- Geography casts for meter-based distance, buffer, and area calculations
- `ST_Buffer` for coverage areas
- `ST_DWithin` for indexed distance searches
- KNN nearest-neighbor search with `<->`
- `ST_Within` for points-in-polygon analysis
- `ST_Distance` for geodesic distances
- `ST_Area` for polygon area
- `ST_AsText` for WKT output

## Project structure

```text
postgis-spatial-analysis/
├── analysis.sql
└── README.md
```

## Author

**Ajay Kumar Tirumali**  
GIS Software Engineer / ArcGIS Consultant · Maryland, USA  
GitHub: [AJJU9512](https://github.com/AJJU9512) · LinkedIn: [ajaykumartirumali](https://www.linkedin.com/in/ajaykumartirumali)
