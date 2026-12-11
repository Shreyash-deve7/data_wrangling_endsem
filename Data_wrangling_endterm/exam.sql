CREATE TABLE drivers (
    driver_id   INTEGER PRIMARY KEY,
    name        VARCHAR(50),
    city        VARCHAR(50),
    referred_by INTEGER,
    rating      REAL
);

CREATE TABLE rides (
    ride_id     INTEGER PRIMARY KEY,
    driver_id   INTEGER,
    rider       VARCHAR(10),
    fare        INTEGER,
    distance_km REAL,
    ride_date   DATE,
    status      VARCHAR(20)
);

INSERT INTO drivers VALUES
(1, 'Arjun',  'Jaipur', NULL, 4.8),
(2, 'Bela',   'Delhi',  1,    4.5),
(3, 'Chirag', 'Jaipur', 1,    4.2),
(4, 'Dimple', 'Mumbai', 2,    4.9),
(5, 'Eshan',  'Delhi',  2,    3.9),
(6, 'Farah',  'Mumbai', NULL, 4.6),
(7, 'Gopal',  'Pune',   3,    4.0);

INSERT INTO rides VALUES
(301, 1, 'R1', 250, 10.0, '2026-11-01', 'Completed'),
(302, 2, 'R2', 400, 18.5, '2026-11-01', 'Completed'),
(303, 1, 'R3', 180,  6.0, '2026-11-02', 'Cancelled'),
(304, 3, 'R1', 320, 14.0, '2026-11-03', 'Completed'),
(305, 4, 'R4', 600, 25.0, '2026-11-03', 'Completed'),
(306, 2, 'R5', 150,  5.0, '2026-11-04', NULL),
(307, 5, 'R2', 280, 12.0, '2026-11-05', 'Completed'),
(308, 1, 'R4', 350, 15.0, '2026-11-06', 'Completed'),
(309, 4, 'R3', 500, 20.0, '2026-11-07', 'Cancelled'),
(310, 3, 'R5', 220,  9.0, '2026-11-08', 'Completed'),
(311, 7, 'R1', 300, 11.0, '2026-11-09', 'Completed'),
(312, 5, 'R4', 450, 19.0, '2026-11-10', 'Completed');


-- B1

SELECT d.name                     AS driver_name,
       COALESCE(r.name, 'Direct') AS referred_by_name
FROM drivers d
LEFT JOIN drivers r
       ON d.referred_by = r.driver_id
ORDER BY d.driver_id;

/*
Output:
driver_name   referred_by_name
Arjun         Direct
Bela          Arjun
Chirag        Arjun
Dimple        Bela
Eshan         Bela
Farah         Direct
Gopal         Chirag
*/


-- B2

SELECT d.name,
       COUNT(r.ride_id) AS completed_rides
FROM drivers d
LEFT JOIN rides r
       ON d.driver_id = r.driver_id
      AND r.status = 'Completed'
GROUP BY d.driver_id, d.name
ORDER BY completed_rides DESC, d.driver_id;

/*
Output:
name     completed_rides
Arjun    2
Chirag   2
Eshan    2
Bela     1
Dimple   1
Gopal    1
Farah    0

Why putting the status filter in WHERE instead of ON gives a wrong answer:
WHERE runs after the LEFT JOIN and removes the rows where status is NULL,
so the LEFT JOIN acts like an INNER JOIN and Farah (0 rides) is dropped.
*/


-- B3

SELECT d.city,
       COUNT(*)                                         AS num_rides,
       SUM(r.fare)                                      AS total_fare,
       ROUND(SUM(r.fare) * 1.0 / SUM(r.distance_km), 2) AS fare_per_km
FROM rides r
JOIN drivers d
  ON r.driver_id = d.driver_id
WHERE r.status = 'Completed'
GROUP BY d.city
HAVING SUM(r.fare) > 500
ORDER BY total_fare DESC;

/*
Output:
city     num_rides   total_fare   fare_per_km
Jaipur   4           1140         23.75
Delhi    3           1130         22.83
Mumbai   1           600          24.00
*/

-- C1

WITH driver_stats AS (
    SELECT d.driver_id, d.name, d.city, d.referred_by,
           COUNT(r.ride_id) AS completed_rides,
           SUM(r.fare)      AS total_fare
    FROM drivers d
    LEFT JOIN rides r
           ON d.driver_id = r.driver_id
          AND r.status = 'Completed'
    GROUP BY d.driver_id, d.name, d.city, d.referred_by
),
city_avg AS (
    SELECT city, AVG(total_fare) AS city_avg
    FROM driver_stats
    GROUP BY city
)
SELECT s.name, s.city, s.total_fare,
       ROUND(c.city_avg, 2) AS city_avg,
       ROUND((s.total_fare - c.city_avg) * 100.0 / c.city_avg, 2) AS pct_above,
       COALESCE(ref.name, 'Direct') AS referred_by_name
FROM driver_stats s
JOIN city_avg c ON s.city = c.city
LEFT JOIN drivers ref ON s.referred_by = ref.driver_id
WHERE s.total_fare > c.city_avg
ORDER BY pct_above DESC;

/*
City averages: Jaipur 570, Delhi 565, Mumbai 600, Pune 300

Output:
name    city     total_fare   city_avg   pct_above   referred_by_name
Eshan   Delhi    730          565.0      29.2        Bela
Arjun   Jaipur   600          570.0      5.26        Direct

Why Dimple (Mumbai) is not in the result:
Farah has no Completed rides, so her total_fare is NULL and AVG ignores it.
Mumbai's city_avg is therefore 600, which is equal to Dimple's total fare (600).
The query keeps only drivers whose total fare is ABOVE the city average,
and 600 > 600 is false, so Dimple is not included.
*/


-- C2 (a)

WITH rider_spend AS (
    SELECT rider, COUNT(*) AS rides, SUM(fare) AS spend
    FROM rides
    WHERE status = 'Completed'
    GROUP BY rider
)
SELECT rider, rides, spend,
       CASE WHEN spend >= 800 THEN 'Premium'
            WHEN spend >= 400 THEN 'Regular'
            ELSE 'Low'
       END AS segment
FROM rider_spend
ORDER BY spend DESC;

/*
Output:
rider   rides   spend   segment
R4      3       1400    Premium
R1      3       870     Premium
R2      2       680     Regular
R5      1       220     Low

R3 has only Cancelled rides, so it has no Completed spend and does not appear.
*/


-- C2 (b)

WITH rider_spend AS (
    SELECT rider, SUM(fare) AS spend
    FROM rides
    WHERE status = 'Completed'
    GROUP BY rider
),
segments AS (
    SELECT rider, spend,
           CASE WHEN spend >= 800 THEN 'Premium'
                WHEN spend >= 400 THEN 'Regular'
                ELSE 'Low'
           END AS segment
    FROM rider_spend
)
SELECT segment, COUNT(*) AS num_riders, SUM(spend) AS total_spend
FROM segments
GROUP BY segment
ORDER BY total_spend DESC;

/*
Output:
segment   num_riders   total_spend
Premium   2            2270
Regular   1            680
Low       1            220
*/


-- C2 (c)

SELECT CASE WHEN status IS NULL THEN 'Unknown' ELSE status END AS status,
       COUNT(*) AS num_rides
FROM rides
GROUP BY CASE WHEN status IS NULL THEN 'Unknown' ELSE status END
ORDER BY num_rides DESC;

/*
Output:
status      num_rides
Completed   9
Cancelled   2
Unknown     1
*/


-- C2 (d)

SELECT d.name,
       SUM(CASE WHEN r.status = 'Cancelled' THEN 1 ELSE 0 END) AS cancelled,
       COUNT(*) AS total_rides,
       ROUND(SUM(CASE WHEN r.status = 'Cancelled' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS cancellation_pct
FROM drivers d
JOIN rides r ON d.driver_id = r.driver_id
GROUP BY d.driver_id, d.name
HAVING SUM(CASE WHEN r.status = 'Cancelled' THEN 1 ELSE 0 END) >= 1
ORDER BY cancellation_pct DESC;

/*
Output:
name     cancelled   total_rides   cancellation_pct
Dimple   1           2             50.0
Arjun    1           3             33.33
*/