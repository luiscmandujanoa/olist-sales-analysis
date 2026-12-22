/* 04 - Business questions.
   Money is in Brazilian reais (BRL). Period: January 2017 to August 2018. */

USE OlistPortfolio;
GO

/* Q1. What are the main numbers? */
SELECT i.revenue, o.orders, i.revenue / o.orders AS avg_order_value, o.customers,
       o.late_pct, o.avg_delivery_days, o.avg_review_score
FROM (SELECT SUM(price) AS revenue FROM dw.fact_order_items WHERE is_valid_sale = 1) AS i
CROSS JOIN (
    SELECT COUNT(*) AS orders,
           COUNT(DISTINCT c.customer_unique_id) AS customers,
           CAST(100.0 * AVG(CAST(o.is_late AS FLOAT)) AS DECIMAL(5,2))   AS late_pct,
           CAST(AVG(CAST(o.delivery_days AS FLOAT)) AS DECIMAL(5,2))     AS avg_delivery_days,
           CAST(AVG(CAST(o.review_score AS FLOAT)) AS DECIMAL(4,2))      AS avg_review_score
    FROM dw.fact_orders AS o
    JOIN dw.dim_customer AS c ON c.customer_id = o.customer_id
    WHERE o.is_valid_sale = 1
) AS o;

/* Q2. How do sales change each month? */
WITH monthly AS (
    SELECT d.year_month_order, d.year_month,
           SUM(i.price) AS revenue, COUNT(DISTINCT i.order_id) AS orders
    FROM dw.fact_order_items AS i
    JOIN dw.dim_date AS d ON d.date_value = i.purchase_date
    WHERE i.is_valid_sale = 1
    GROUP BY d.year_month_order, d.year_month
)
SELECT year_month, revenue, orders,
       CAST(100.0 * (revenue / LAG(revenue) OVER (ORDER BY year_month_order) - 1) AS DECIMAL(8,1)) AS change_vs_last_month_pct
FROM monthly
ORDER BY year_month_order;

/* Q3. How much did sales grow? Same months in both years: January to August. */
SELECT d.year_number, SUM(i.price) AS revenue, COUNT(DISTINCT i.order_id) AS orders,
       SUM(i.price) / COUNT(DISTINCT i.order_id) AS avg_order_value
FROM dw.fact_order_items AS i
JOIN dw.dim_date AS d ON d.date_value = i.purchase_date
WHERE i.is_valid_sale = 1 AND d.month_number <= 8
GROUP BY d.year_number
ORDER BY d.year_number;

/* Q4. Which categories bring the most revenue? */
WITH category AS (
    SELECT p.category_name, SUM(i.price) AS revenue, COUNT(DISTINCT i.order_id) AS orders
    FROM dw.fact_order_items AS i
    JOIN dw.dim_product AS p ON p.product_id = i.product_id
    WHERE i.is_valid_sale = 1
    GROUP BY p.category_name
)
SELECT RANK() OVER (ORDER BY revenue DESC) AS position, category_name, revenue, orders,
       CAST(100 * revenue / SUM(revenue) OVER () AS DECIMAL(5,1)) AS share_pct,
       CAST(100 * SUM(revenue) OVER (ORDER BY revenue DESC ROWS UNBOUNDED PRECEDING)
                / SUM(revenue) OVER () AS DECIMAL(5,1)) AS cumulative_share_pct
FROM category
ORDER BY revenue DESC;

/* Q5. How do sales and delivery change by customer state? */
WITH sales AS (
    SELECT c.state_code, c.state_name, SUM(i.price) AS revenue
    FROM dw.fact_order_items AS i
    JOIN dw.dim_customer AS c ON c.customer_id = i.customer_id
    WHERE i.is_valid_sale = 1
    GROUP BY c.state_code, c.state_name
), service AS (
    SELECT c.state_code, COUNT(*) AS orders,
           AVG(CAST(o.delivery_days AS FLOAT)) AS avg_delivery_days,
           100 * AVG(CAST(o.is_late AS FLOAT)) AS late_pct,
           AVG(CAST(o.review_score AS FLOAT))  AS avg_review_score
    FROM dw.fact_orders AS o
    JOIN dw.dim_customer AS c ON c.customer_id = o.customer_id
    WHERE o.is_valid_sale = 1
    GROUP BY c.state_code
)
SELECT s.state_code, s.state_name, s.revenue, v.orders,
       CAST(100 * s.revenue / SUM(s.revenue) OVER () AS DECIMAL(5,1)) AS share_pct,
       CAST(v.avg_delivery_days AS DECIMAL(5,1)) AS avg_delivery_days,
       CAST(v.late_pct AS DECIMAL(5,1))          AS late_pct,
       CAST(v.avg_review_score AS DECIMAL(4,2))  AS avg_review_score
FROM sales AS s
JOIN service AS v ON v.state_code = s.state_code
ORDER BY s.revenue DESC;

/* Q6. Do late orders get lower review scores? */
SELECT o.delay_group, COUNT(*) AS orders,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,1)) AS share_of_orders_pct,
       CAST(AVG(CAST(o.review_score AS FLOAT)) AS DECIMAL(4,2)) AS avg_review_score,
       CAST(100.0 * SUM(CASE WHEN o.review_score = 1 THEN 1 ELSE 0 END)
                  / COUNT(o.review_score) AS DECIMAL(5,1)) AS one_star_pct
FROM dw.fact_orders AS o
WHERE o.is_valid_sale = 1 AND o.is_delivered = 1
GROUP BY o.delay_group, o.delay_group_order
ORDER BY o.delay_group_order;

/* Q7. In which months were deliveries worst? */
SELECT d.year_month, COUNT(*) AS delivered_orders,
       CAST(100 * AVG(CAST(o.is_late AS FLOAT)) AS DECIMAL(5,1)) AS late_pct,
       CAST(AVG(CAST(o.review_score AS FLOAT)) AS DECIMAL(4,2))  AS avg_review_score
FROM dw.fact_orders AS o
JOIN dw.dim_date AS d ON d.date_value = o.purchase_date
WHERE o.is_valid_sale = 1 AND o.is_delivered = 1
GROUP BY d.year_month, d.year_month_order
ORDER BY d.year_month_order;

/* Q8. How many customers buy again? */
WITH per_customer AS (
    SELECT c.customer_unique_id, COUNT(DISTINCT i.order_id) AS orders, SUM(i.price) AS revenue
    FROM dw.fact_order_items AS i
    JOIN dw.dim_customer AS c ON c.customer_id = i.customer_id
    WHERE i.is_valid_sale = 1
    GROUP BY c.customer_unique_id
)
SELECT CASE WHEN orders = 1 THEN 'One order' ELSE 'Two or more orders' END AS customer_group,
       COUNT(*) AS customers,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,2)) AS share_of_customers_pct,
       CAST(100 * SUM(revenue) / SUM(SUM(revenue)) OVER () AS DECIMAL(5,2)) AS share_of_revenue_pct,
       CAST(AVG(revenue) AS DECIMAL(10,2)) AS avg_revenue_per_customer
FROM per_customer
GROUP BY CASE WHEN orders = 1 THEN 'One order' ELSE 'Two or more orders' END
ORDER BY customer_group;

/* Q9. Does revenue depend on a few sellers? Group 1 = the top 10% of sellers. */
WITH per_seller AS (
    SELECT seller_id, SUM(price) AS revenue
    FROM dw.fact_order_items
    WHERE is_valid_sale = 1
    GROUP BY seller_id
), grouped AS (
    SELECT revenue, NTILE(10) OVER (ORDER BY revenue DESC) AS seller_group
    FROM per_seller
)
SELECT seller_group, COUNT(*) AS sellers, SUM(revenue) AS revenue,
       CAST(100 * SUM(revenue) / SUM(SUM(revenue)) OVER () AS DECIMAL(5,1)) AS share_pct
FROM grouped
GROUP BY seller_group
ORDER BY seller_group;

/* Q10. How do customers pay? */
WITH order_value AS (
    SELECT order_id, SUM(price) AS revenue FROM dw.fact_order_items WHERE is_valid_sale = 1 GROUP BY order_id
)
SELECT o.main_payment_type, COUNT(*) AS orders,
       CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,1)) AS share_of_orders_pct,
       CAST(AVG(v.revenue) AS DECIMAL(10,2)) AS avg_order_value,
       CAST(AVG(CAST(o.max_installments AS FLOAT)) AS DECIMAL(4,1)) AS avg_installments
FROM dw.fact_orders AS o
JOIN order_value AS v ON v.order_id = o.order_id
GROUP BY o.main_payment_type
ORDER BY orders DESC;
GO
