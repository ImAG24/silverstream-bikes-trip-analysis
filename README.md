# SILVERSTREAM BIKES: How a city rides

A SQL analysis of SilverStream Bikes's data, answering the questions Mitchell, the operations lead, asked. Every answer is a single SQLite query.

> Silverstream Bikes runs the city's bike share: 18 docking stations and a fleet of shared bikes. Mitchell, the operations lead, has a month of trip data (June 2025) and two problems: deciding where to add docks, and how to win more members. He's asked you to dig in.

## Contents

1. [The busiest stations](#1-the-busiest-stations)
2. [Rush hours](#2-rush-hours)
3. [Members vs casual riders](#3-members-vs-casual-riders)
4. [Round trips](#4-round-trips)
5. [Popular routes](#5-popular-routes)
6. [Weekdays vs weekends](#6-weekdays-vs-weekends)
7. [Where bikes pile up](#7-where-bikes-pile-up)
8. [Each station's longest ride](#8-each-stations-longest-ride)

## The data

| table | rows | what's in it |
| --- | ---: | --- |
| `stations` | 18 | The 18 docking stations. |
| `trips` | 1770 | Every trip in June 2025. |

- **stations**: `id`, `name`, `area` (Centre, Riverside, North or East), `docks` (how many bikes the station holds)
- **trips**: `id`, `bike_id`, `start_station` (a stations.id), `end_station` (a stations.id), `started_at` ('YYYY-MM-DD HH:MM'), `minutes` (how long the ride took), `rider` (member (a yearly pass) or casual (pay per ride))

## Questions and answers

### 1. The busiest stations

> “Where do most rides start? Give me the top five.” (Mitchell, the operations lead)

**The question:** The 5 stations with the most trips starting there: station name, area and trips. Most trips first; ties by station name.

```sql
SELECT s.name AS station, s.area, COUNT(start_station) AS trips
FROM trips t
JOIN stations s ON s.id = t.start_station
GROUP BY s.id, s.name, s.area
ORDER BY trips DESC, station
LIMIT 5
```

**Result** (5 rows)

| station | area | trips |
| --- | --- | ---: |
| Central Station | Centre | 208 |
| Riverside Park | Riverside | 182 |
| University | North | 145 |
| Harbour Square | Riverside | 138 |
| Market Street | Centre | 134 |

**Finding:** Central Station is the busiest. Two Riverside stations also make it to the top 5, apart from the two Central and a North area station.

### 2. Rush hours

> “When are the bikes busiest? I need to know when to send the vans to rebalance.” (Mitchell, the operations lead)

**The question:** The number of trips that start in each hour of the day: hour (a number, 0 to 23) and trips. Only hours with trips. Earliest hour first.

```sql
SELECT CAST(strftime('%H',t.started_at)AS INT) AS hour, COUNT(*) AS trips
FROM trips t
GROUP BY hour
ORDER BY hour
```

**Result** (first 10 of 17 rows)

| hour | trips |
| ---: | ---: |
| 6 | 13 |
| 7 | 111 |
| 8 | 186 |
| 9 | 93 |
| 10 | 85 |
| 11 | 125 |
| 12 | 131 |
| 13 | 110 |
| 14 | 118 |
| 15 | 103 |

**Finding:** The two busiest hours are 8am morning and 5pm evening. While the entirety of the day is busier from 11am till 6pm with minimum 100 trips at least.

### 3. Members vs casual riders

> “How differently do members and casual riders use the bikes?” (Mitchell, the operations lead)

**The question:** For each rider type: trips, the average trip length in minutes (rounded to 1 decimal) and the longest trip. Rider type A→Z.

```sql
SELECT rider, COUNT(*) AS trips, ROUND(AVG(minutes),1) AS avg_minutes, MAX(minutes) AS longest
FROM trips
GROUP BY rider
ORDER BY rider ASC
```

**Result** (2 rows)

| rider | trips | avg_minutes | longest |
| --- | ---: | ---: | ---: |
| casual | 567 | 36.3 | 108 |
| member | 1203 | 12.4 | 40 |

**Finding:** Members take more than double the rides compared to casual riders. However, casual riders on average spend 3x more time on rides than members.

### 4. Round trips

> “How many rides end where they started? Those are people out for fun, not getting somewhere.” (Mitchell, the operations lead)

**The question:** For each rider type: trips, round trips (the same start and end station) and round trips as a percentage of trips (rounded to 1 decimal). Rider type A→Z.

```sql
SELECT rider, COUNT(*) AS trips, SUM(CASE WHEN start_station=end_station THEN 1 ELSE 0 END) AS round_trips, ROUND(100.0 * SUM(CASE WHEN start_station = end_station THEN 1 ELSE 0 END)/COUNT(*),1) AS round_pct
FROM trips
GROUP BY rider
ORDER BY rider
```

**Result** (2 rows)

| rider | trips | round_trips | round_pct |
| --- | ---: | ---: | ---: |
| casual | 567 | 193 | 34 |
| member | 1203 | 13 | 1.1 |

**Finding:** Around 1/3rd of casual riders takes round trips; members almost never take a round trip (about 1%).

### 5. Popular routes

> “Which journeys do people make most? If a route is popular we might add docks at both ends.” (Mitchell, the operations lead)

**The question:** The 5 most common routes between two different stations (A to B and B to A count separately): from station name, to station name, trips. Most trips first; ties by from station, then to station.

```sql
SELECT s1.name AS from_station, s2.name AS to_station, COUNT(*) AS trips
FROM trips t
JOIN stations s1 ON s1.id = t.start_station
JOIN stations s2 ON s2.id = t.end_station
WHERE s1.name <> s2.name
GROUP BY s1.name, s2.name
ORDER BY trips DESC
LIMIT 5
```

**Result** (5 rows)

| from_station | to_station | trips |
| --- | --- | ---: |
| Harbour Square | Central Station | 24 |
| University | Market Street | 20 |
| Central Station | Cathedral Green | 18 |
| Central Station | University | 18 |
| Central Station | Museum Quarter | 17 |

**Finding:** Harbour Square to Central Station is the route with the most trips. Also, three of the top five routes starts from Central Station.

### 6. Weekdays vs weekends

> “Are weekends busier than weekdays? Careful: there are more weekdays in a month.” (Mitchell, the operations lead)

**The question:** Split trips into 'weekday' and 'weekend' (Saturday and Sunday). For each: the number of days, trips, trips per day (rounded to 1 decimal) and average minutes (rounded to 1 decimal). 'weekday' first.

```sql
SELECT CASE WHEN strftime('%w', started_at) IN ('0', '6') THEN 'weekend' ELSE 'weekday' END AS day_type,
       COUNT(DISTINCT date(started_at)) AS days,
       COUNT(*) AS trips,
       ROUND(1.0 * COUNT(*) / COUNT(DISTINCT date(started_at)), 1) AS trips_per_day,
       ROUND(AVG(minutes), 1) AS avg_minutes
FROM trips
GROUP BY day_type
ORDER BY day_type
```

**Result** (2 rows)

| day_type | days | trips | trips_per_day | avg_minutes |
| --- | ---: | ---: | ---: | ---: |
| weekday | 21 | 1224 | 58.3 | 16.8 |
| weekend | 9 | 546 | 60.7 | 27.3 |

**Finding:** Weekdays have more trips than weekends, but trips per day on weekends are slightly more compared to weekdays, Also, on weekends, rides are on average longer than that of weekdays

### 7. Where bikes pile up

> “Some stations are always full and others are always empty. Which stations gain the most bikes over the month?” (Mitchell, the operations lead)

**The question:** For every station: departures (trips starting there), arrivals (trips ending there) and net = arrivals − departures. Show the 5 with the biggest net gain, biggest first; ties by station name.

```sql
WITH b AS (SELECT s.id AS station_id, s.name AS station, COUNT(t.id) AS departures
FROM stations s
LEFT JOIN trips t ON s.id = t.start_station
GROUP BY s.id, s.name),
e AS (SELECT s.id AS station_id, COUNT(t.id) AS arrivals
FROM stations s
LEFT JOIN trips t ON s.id = t.end_station
GROUP BY s.id)

SELECT b.station, b.departures, e.arrivals, e.arrivals - b.departures AS net
FROM b
LEFT JOIN e ON e.station_id = b.station_id
ORDER BY net DESC, b.station ASC
LIMIT 5
```

**Result** (5 rows)

| station | departures | arrivals | net |
| --- | ---: | ---: | ---: |
| Cathedral Green | 69 | 105 | 36 |
| Market Street | 134 | 160 | 26 |
| Old Town Hall | 126 | 150 | 24 |
| Museum Quarter | 95 | 110 | 15 |
| The Docks | 51 | 64 | 13 |

**Finding:** Market Street and Old Town Hall are the only stations in Top 5 with minimum 120 trips on both Departures and Arrivals.

### 8. Each station's longest ride

> “For a fun social post: what's the longest ride that started at each station?” (Mitchell, the operations lead)

**The question:** For every station, its single longest trip (if two tie, the one with the lower trip id): station name, trip id, minutes and rider type. Station name A→Z.

```sql
WITH ranked AS (SELECT t.*, ROW_NUMBER() OVER (PARTITION BY start_station ORDER BY minutes DESC, id) AS n
FROM trips t)
SELECT s.name AS station, r.id AS trip_id, r.minutes, r.rider
FROM ranked r
JOIN stations s ON s.id = r.start_station
WHERE r.n = 1
ORDER BY station
```

**Result** (first 10 of 18 rows)

| station | trip_id | minutes | rider |
| --- | ---: | ---: | --- |
| Arena | 1239 | 75 | casual |
| Botanic Gardens | 355 | 98 | casual |
| Bridge Street | 860 | 84 | casual |
| Canal Basin | 1592 | 94 | casual |
| Cathedral Green | 804 | 88 | casual |
| Central Station | 10 | 108 | casual |
| Harbour Square | 452 | 103 | casual |
| Hospital | 496 | 92 | casual |
| Leisure Centre | 1680 | 46 | casual |
| Library | 889 | 78 | casual |

**Finding:** Every station's longest ride was by a casual rider, with most of the rides above 90 minutes.

## SQL used

`JOIN` · `GROUP BY` · `ORDER BY … LIMIT` · `strftime` · `CAST` · `AVG` · `MAX` · `comparing two columns` · `SUM(condition)` · `joining the same table twice` · `aliases` · `GROUP BY two columns` · `CASE` · `strftime('%w')` · `COUNT(DISTINCT date)` · `rates, not totals` · `CTEs` · `LEFT JOIN` · `COALESCE` · `ROW_NUMBER` · `PARTITION BY` · `top-1 per group`

## Files

- `README.md`: this write-up
- `data.sql`: the tables and their rows
- `queries.sql`: every query above, in order

---
