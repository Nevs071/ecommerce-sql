WITH m AS (
  SELECT date_trunc('month', order_date) AS month,
         SUM(total_amount) AS revenue
  FROM "order"
  WHERE status IN ('paid','shipped','delivered')
  GROUP BY 1
)
SELECT month::date,
       revenue,
       revenue - LAG(revenue) OVER (ORDER BY month) AS mom_delta
FROM m
ORDER BY month;