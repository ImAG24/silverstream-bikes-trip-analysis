-- Silverstream Bikes: How a city rides

-- 1. The busiest stations
-- The 5 stations with the most trips starting there: station name, area and trips. Most trips first; ties by station name.
SELECT s.name AS station, s.area, COUNT(start_station) AS trips
FROM trips t
JOIN stations s ON s.id = t.start_station
GROUP BY s.id, s.name, s.area
ORDER BY trips DESC, station
LIMIT 5;

-- 2. Rush hours
-- The number of trips that start in each hour of the day: hour (a number, 0 to 23) and trips. Only hours with trips. Earliest hour first.
SELECT CAST(strftime('%H',t.started_at)AS INT) AS hour, COUNT(*) AS trips
FROM trips t
GROUP BY hour
ORDER BY hour;

-- 3. Members vs casual riders
-- For each rider type: trips, the average trip length in minutes (rounded to 1 decimal) and the longest trip. Rider type A→Z.
SELECT rider, COUNT(*) AS trips, ROUND(AVG(minutes),1) AS avg_minutes, MAX(minutes) AS longest
FROM trips
GROUP BY rider
ORDER BY rider ASC;

-- 4. Round trips
-- For each rider type: trips, round trips (the same start and end station) and round trips as a percentage of trips (rounded to 1 decimal). Rider type A→Z.
SELECT rider, COUNT(*) AS trips, SUM(CASE WHEN start_station=end_station THEN 1 ELSE 0 END) AS round_trips, ROUND(100.0 * SUM(CASE WHEN start_station = end_station THEN 1 ELSE 0 END)/COUNT(*),1) AS round_pct
FROM trips
GROUP BY rider
ORDER BY rider;

-- 5. Popular routes
-- The 5 most common routes between two different stations (A to B and B to A count separately): from station name, to station name, trips. Most trips first; ties by from station, then to station.
SELECT s1.name AS from_station, s2.name AS to_station, COUNT(*) AS trips
FROM trips t
JOIN stations s1 ON s1.id = t.start_station
JOIN stations s2 ON s2.id = t.end_station
WHERE s1.name <> s2.name
GROUP BY s1.name, s2.name
ORDER BY trips DESC
LIMIT 5;

-- 6. Weekdays vs weekends
-- Split trips into 'weekday' and 'weekend' (Saturday and Sunday). For each: the number of days, trips, trips per day (rounded to 1 decimal) and average minutes (rounded to 1 decimal). 'weekday' first.
SELECT CASE WHEN strftime('%w', started_at) IN ('0', '6') THEN 'weekend' ELSE 'weekday' END AS day_type,
       COUNT(DISTINCT date(started_at)) AS days,
       COUNT(*) AS trips,
       ROUND(1.0 * COUNT(*) / COUNT(DISTINCT date(started_at)), 1) AS trips_per_day,
       ROUND(AVG(minutes), 1) AS avg_minutes
FROM trips
GROUP BY day_type
ORDER BY day_type;

-- 7. Where bikes pile up
-- For every station: departures (trips starting there), arrivals (trips ending there) and net = arrivals − departures. Show the 5 with the biggest net gain, biggest first; ties by station name.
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
LIMIT 5;

-- 8. Each station's longest ride
-- For every station, its single longest trip (if two tie, the one with the lower trip id): station name, trip id, minutes and rider type. Station name A→Z.
WITH ranked AS (SELECT t.*, ROW_NUMBER() OVER (PARTITION BY start_station ORDER BY minutes DESC, id) AS n
FROM trips t)
SELECT s.name AS station, r.id AS trip_id, r.minutes, r.rider
FROM ranked r
JOIN stations s ON s.id = r.start_station
WHERE r.n = 1
ORDER BY station;
