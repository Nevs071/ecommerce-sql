WITH recent AS (
  SELECT DISTINCT customer_id
  FROM "order"
  WHERE status IN ('paid','shipped','delivered')
    AND order_date >= NOW() - INTERVAL '90 days'
),
active_last_year AS (
  SELECT DISTINCT customer_id
  FROM "order"
  WHERE status IN ('paid','shipped','delivered')
    AND order_date >= NOW() - INTERVAL '365 days'
)
SELECT
  c.id, c.first_name, c.last_name, c.email,
  MAX(o.order_date) AS last_order_date,
  SUM(o.total_amount) FILTER (WHERE o.order_date >= NOW() - INTERVAL '365 days') AS last_year_spend
FROM customer c
JOIN "order" o ON o.customer_id = c.id AND o.status IN ('paid','shipped','delivered')
WHERE c.id IN (SELECT * FROM active_last_year)
  AND c.id NOT IN (SELECT * FROM recent)
GROUP BY c.id
ORDER BY last_order_date DESC
LIMIT 100;