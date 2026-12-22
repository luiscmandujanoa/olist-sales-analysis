/* 03 - Data quality checks.
   Part A must return only 'OK'. Part B shows known limits of the source data. */

USE OlistPortfolio;
GO

/* A. Checks that must pass */
SELECT check_name, difference, CASE WHEN difference = 0 THEN 'OK' ELSE 'REVIEW' END AS result
FROM (
    SELECT 'All customers were loaded' AS check_name,
           (SELECT COUNT(*) FROM raw.customers) - (SELECT COUNT(*) FROM dw.dim_customer) AS difference
    UNION ALL
    SELECT 'All products were loaded',
           (SELECT COUNT(*) FROM raw.products) - (SELECT COUNT(*) FROM dw.dim_product)
    UNION ALL
    SELECT 'Orders in the period match the raw table',
           (SELECT COUNT(*) FROM raw.orders
            WHERE order_purchase_timestamp >= '2017-01-01' AND order_purchase_timestamp < '2018-09-01')
           - (SELECT COUNT(*) FROM dw.fact_orders)
    UNION ALL
    SELECT 'Item prices match the raw table (in cents)',
           (SELECT CAST(SUM(CONVERT(DECIMAL(10,2), i.price)) * 100 AS BIGINT)
            FROM raw.order_items AS i JOIN raw.orders AS o ON o.order_id = i.order_id
            WHERE o.order_purchase_timestamp >= '2017-01-01' AND o.order_purchase_timestamp < '2018-09-01')
           - (SELECT CAST(SUM(price) * 100 AS BIGINT) FROM dw.fact_order_items)
    UNION ALL
    SELECT 'Raw dates that could not be converted',
           (SELECT COUNT(*) FROM raw.orders
            WHERE TRY_CONVERT(DATETIME2(0), order_purchase_timestamp, 120) IS NULL
               OR TRY_CONVERT(DATETIME2(0), order_estimated_delivery_date, 120) IS NULL
               OR (order_delivered_customer_date IS NOT NULL
                   AND TRY_CONVERT(DATETIME2(0), order_delivered_customer_date, 120) IS NULL))
    UNION ALL
    SELECT 'Items with zero or negative price', (SELECT COUNT(*) FROM dw.fact_order_items WHERE price <= 0)
    UNION ALL
    SELECT 'Orders delivered before the purchase', (SELECT COUNT(*) FROM dw.fact_orders WHERE delivery_days < 0)
    UNION ALL
    SELECT 'Review scores outside 1 to 5', (SELECT COUNT(*) FROM dw.fact_orders WHERE review_score NOT BETWEEN 1 AND 5)
) AS checks;

/* B. Known limits of the source data */
SELECT 'Orders outside Jan 2017 - Aug 2018 (not used)' AS note,
       (SELECT COUNT(*) FROM raw.orders) - (SELECT COUNT(*) FROM dw.fact_orders) AS row_count
UNION ALL SELECT 'Canceled or unavailable orders, or orders without items (not counted as sales)',
       (SELECT COUNT(*) FROM dw.fact_orders WHERE is_valid_sale = 0)
UNION ALL SELECT 'Orders marked delivered but without a delivery date',
       (SELECT COUNT(*) FROM dw.fact_orders WHERE order_status = 'delivered' AND is_delivered = 0)
UNION ALL SELECT 'Orders without a review',
       (SELECT COUNT(*) FROM dw.fact_orders WHERE review_score IS NULL)
UNION ALL SELECT 'Orders with more than one review (last one is used)',
       (SELECT COUNT(*) FROM (SELECT order_id FROM raw.order_reviews GROUP BY order_id HAVING COUNT(*) > 1) AS x)
UNION ALL SELECT 'Products without a category (shown as Unknown)',
       (SELECT COUNT(*) FROM dw.dim_product WHERE category_name = N'Unknown');
GO
