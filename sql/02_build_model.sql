/* 02 - Clean the raw data and build a star schema for reporting.

   Business rules
   - Period: January 2017 to August 2018. Months outside this range are almost empty.
   - Valid sale: any order that is not 'canceled' or 'unavailable' and has at least one item.
   - Revenue: sum of item prices. Freight is kept in a separate column.
   - Late order: a delivered order that arrived after the estimated date (by calendar day).
   - Review score: the most recent review of each order.
   Safe to run again. */

USE OlistPortfolio;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
DROP TABLE IF EXISTS dw.fact_order_items, dw.fact_orders;
DROP TABLE IF EXISTS dw.dim_customer, dw.dim_product, dw.dim_seller, dw.dim_date;
GO

CREATE TABLE dw.dim_date (
    date_value        DATE         NOT NULL CONSTRAINT PK_dim_date PRIMARY KEY,
    year_number       SMALLINT     NOT NULL,
    month_number      TINYINT      NOT NULL,
    month_name        VARCHAR(3)   NOT NULL,
    year_month        VARCHAR(8)   NOT NULL,   -- 'Jan 2017'
    year_month_order  INT          NOT NULL    -- 201701, used to sort year_month
);

CREATE TABLE dw.dim_customer (
    customer_id         CHAR(32)       NOT NULL CONSTRAINT PK_dim_customer PRIMARY KEY,
    customer_unique_id  CHAR(32)       NOT NULL,   -- the real person
    city                NVARCHAR(100)  NOT NULL,
    state_code          CHAR(2)        NOT NULL,
    state_name          NVARCHAR(30)   NOT NULL
);

CREATE TABLE dw.dim_product (
    product_id     CHAR(32)       NOT NULL CONSTRAINT PK_dim_product PRIMARY KEY,
    category_name  NVARCHAR(100)  NOT NULL
);

CREATE TABLE dw.dim_seller (
    seller_id   CHAR(32)       NOT NULL CONSTRAINT PK_dim_seller PRIMARY KEY,
    city        NVARCHAR(100)  NOT NULL,
    state_code  CHAR(2)        NOT NULL
);

CREATE TABLE dw.fact_orders (
    order_id           CHAR(32)       NOT NULL CONSTRAINT PK_fact_orders PRIMARY KEY,
    customer_id        CHAR(32)       NOT NULL CONSTRAINT FK_orders_customer REFERENCES dw.dim_customer (customer_id),
    purchase_date      DATE           NOT NULL CONSTRAINT FK_orders_date REFERENCES dw.dim_date (date_value),
    order_status       VARCHAR(20)    NOT NULL,
    is_valid_sale      BIT            NOT NULL,
    is_delivered       BIT            NOT NULL,
    delivery_days      INT            NULL,      -- purchase to delivery
    days_vs_estimate   INT            NULL,      -- positive = late, negative = early
    is_late            BIT            NULL,
    delay_group        VARCHAR(25)    NOT NULL,
    delay_group_order  TINYINT        NOT NULL,   -- used to sort delay_group
    review_score       TINYINT        NULL,
    main_payment_type  VARCHAR(20)    NOT NULL,
    max_installments   INT            NULL
);

CREATE TABLE dw.fact_order_items (
    order_id       CHAR(32)       NOT NULL CONSTRAINT FK_items_order REFERENCES dw.fact_orders (order_id),
    order_item_id  SMALLINT       NOT NULL,
    customer_id    CHAR(32)       NOT NULL CONSTRAINT FK_items_customer REFERENCES dw.dim_customer (customer_id),
    product_id     CHAR(32)       NOT NULL CONSTRAINT FK_items_product REFERENCES dw.dim_product (product_id),
    seller_id      CHAR(32)       NOT NULL CONSTRAINT FK_items_seller REFERENCES dw.dim_seller (seller_id),
    purchase_date  DATE           NOT NULL CONSTRAINT FK_items_date REFERENCES dw.dim_date (date_value),
    is_valid_sale  BIT            NOT NULL,
    price          DECIMAL(10,2)  NOT NULL,
    freight_value  DECIMAL(10,2)  NOT NULL,
    CONSTRAINT PK_fact_order_items PRIMARY KEY (order_id, order_item_id)
);
GO

/* ---------- Dimensions ---------- */

WITH numbers AS (
    SELECT TOP (730) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS n
    FROM sys.all_objects AS a CROSS JOIN sys.all_objects AS b
), days AS (
    SELECT DATEADD(DAY, n, CAST('20170101' AS DATE)) AS d FROM numbers
)
INSERT INTO dw.dim_date (date_value, year_number, month_number, month_name, year_month, year_month_order)
SELECT d, YEAR(d), MONTH(d), m.month_name,
       CONCAT(m.month_name, ' ', YEAR(d)),
       YEAR(d) * 100 + MONTH(d)
FROM days
/* Month names are cut from a fixed text, so the result does not depend on the server language. */
CROSS APPLY (SELECT SUBSTRING('JanFebMarAprMayJunJulAugSepOctNovDec', MONTH(d) * 3 - 2, 3) AS month_name) AS m;

INSERT INTO dw.dim_customer (customer_id, customer_unique_id, city, state_code, state_name)
SELECT c.customer_id, c.customer_unique_id, LOWER(TRIM(c.customer_city)), c.customer_state, s.state_name
FROM raw.customers AS c
JOIN (VALUES
    ('AC', N'Acre'), ('AL', N'Alagoas'), ('AM', N'Amazonas'), ('AP', N'Amapá'), ('BA', N'Bahia'),
    ('CE', N'Ceará'), ('DF', N'Distrito Federal'), ('ES', N'Espírito Santo'), ('GO', N'Goiás'),
    ('MA', N'Maranhão'), ('MG', N'Minas Gerais'), ('MS', N'Mato Grosso do Sul'), ('MT', N'Mato Grosso'),
    ('PA', N'Pará'), ('PB', N'Paraíba'), ('PE', N'Pernambuco'), ('PI', N'Piauí'), ('PR', N'Paraná'),
    ('RJ', N'Rio de Janeiro'), ('RN', N'Rio Grande do Norte'), ('RO', N'Rondônia'), ('RR', N'Roraima'),
    ('RS', N'Rio Grande do Sul'), ('SC', N'Santa Catarina'), ('SE', N'Sergipe'), ('SP', N'São Paulo'),
    ('TO', N'Tocantins')
) AS s (state_code, state_name) ON s.state_code = c.customer_state;

INSERT INTO dw.dim_product (product_id, category_name)
SELECT p.product_id,
       CASE
           WHEN p.product_category_name IS NULL THEN N'Unknown'
           WHEN p.product_category_name = N'pc_gamer' THEN N'Pc gamer'
           WHEN p.product_category_name = N'portateis_cozinha_e_preparadores_de_alimentos' THEN N'Portable kitchen appliances'
           /* 'health_beauty' becomes 'Health beauty' */
           ELSE CONCAT(UPPER(LEFT(e.name_en, 1)), REPLACE(SUBSTRING(e.name_en, 2, 100), N'_', N' '))
       END
FROM raw.products AS p
LEFT JOIN raw.category_translation AS t ON t.product_category_name = p.product_category_name
CROSS APPLY (SELECT COALESCE(t.product_category_name_english, p.product_category_name) AS name_en) AS e;

INSERT INTO dw.dim_seller (seller_id, city, state_code)
SELECT seller_id, LOWER(TRIM(seller_city)), seller_state
FROM raw.sellers;
GO

/* ---------- Facts ---------- */

WITH orders_typed AS (
    SELECT order_id, customer_id, order_status,
           TRY_CONVERT(DATETIME2(0), order_purchase_timestamp, 120)       AS purchased_at,
           TRY_CONVERT(DATETIME2(0), order_delivered_customer_date, 120)  AS delivered_at,
           TRY_CONVERT(DATETIME2(0), order_estimated_delivery_date, 120)  AS estimated_at
    FROM raw.orders
), last_review AS (
    SELECT order_id, TRY_CONVERT(TINYINT, review_score) AS review_score,
           ROW_NUMBER() OVER (PARTITION BY order_id
                              ORDER BY TRY_CONVERT(DATETIME2(0), review_answer_timestamp, 120) DESC, review_id) AS rn
    FROM raw.order_reviews
), payment_by_type AS (
    SELECT order_id, payment_type,
           SUM(TRY_CONVERT(DECIMAL(10,2), payment_value))  AS paid,
           MAX(TRY_CONVERT(INT, payment_installments))     AS installments
    FROM raw.order_payments
    GROUP BY order_id, payment_type
), main_payment AS (
    SELECT order_id, payment_type,
           MAX(installments) OVER (PARTITION BY order_id) AS max_installments,
           ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY paid DESC, payment_type) AS rn
    FROM payment_by_type
)
INSERT INTO dw.fact_orders (order_id, customer_id, purchase_date, order_status, is_valid_sale, is_delivered,
                            delivery_days, days_vs_estimate, is_late, delay_group, delay_group_order,
                            review_score, main_payment_type, max_installments)
SELECT o.order_id, o.customer_id, CAST(o.purchased_at AS DATE), o.order_status,
       v.is_valid_sale, d.is_delivered,
       CASE WHEN d.is_delivered = 1 THEN DATEDIFF(DAY, o.purchased_at, o.delivered_at) END,
       x.days_vs_estimate,
       CASE WHEN x.days_vs_estimate > 0 THEN 1 WHEN x.days_vs_estimate <= 0 THEN 0 END,
       g.delay_group, g.delay_group_order,
       r.review_score,
       COALESCE(CASE p.payment_type WHEN 'credit_card' THEN 'Credit card'
                                    WHEN 'debit_card'  THEN 'Debit card'
                                    WHEN 'boleto'      THEN 'Boleto'
                                    WHEN 'voucher'     THEN 'Voucher' END, 'Unknown'),
       p.max_installments
FROM orders_typed AS o
LEFT JOIN last_review  AS r ON r.order_id = o.order_id AND r.rn = 1
LEFT JOIN main_payment AS p ON p.order_id = o.order_id AND p.rn = 1
CROSS APPLY (SELECT CASE WHEN o.order_status NOT IN ('canceled', 'unavailable')
                          AND EXISTS (SELECT 1 FROM raw.order_items AS i WHERE i.order_id = o.order_id)
                         THEN 1 ELSE 0 END AS is_valid_sale) AS v
CROSS APPLY (SELECT CASE WHEN o.order_status = 'delivered' AND o.delivered_at IS NOT NULL
                         THEN 1 ELSE 0 END AS is_delivered) AS d
CROSS APPLY (SELECT CASE WHEN d.is_delivered = 1
                         THEN DATEDIFF(DAY, o.estimated_at, o.delivered_at) END AS days_vs_estimate) AS x
CROSS APPLY (SELECT TOP (1) delay_group, delay_group_order
             FROM (VALUES (1, 0, 'On time or early'), (2, 3, '1 to 3 days late'),
                          (3, 7, '4 to 7 days late'), (4, 100000, 'More than 7 days late'),
                          (5, NULL, 'Not delivered')) AS t (delay_group_order, max_days, delay_group)
             WHERE x.days_vs_estimate <= t.max_days OR t.max_days IS NULL
             ORDER BY delay_group_order) AS g
WHERE o.purchased_at >= '20170101' AND o.purchased_at < '20180901';

INSERT INTO dw.fact_order_items (order_id, order_item_id, customer_id, product_id, seller_id,
                                 purchase_date, is_valid_sale, price, freight_value)
SELECT i.order_id, i.order_item_id, o.customer_id, i.product_id, i.seller_id,
       o.purchase_date, o.is_valid_sale,
       CONVERT(DECIMAL(10,2), i.price), CONVERT(DECIMAL(10,2), i.freight_value)
FROM raw.order_items AS i
JOIN dw.fact_orders AS o ON o.order_id = i.order_id;
GO

CREATE INDEX IX_orders_date  ON dw.fact_orders (purchase_date) INCLUDE (is_valid_sale, is_late, review_score);
CREATE INDEX IX_items_date   ON dw.fact_order_items (purchase_date) INCLUDE (is_valid_sale, price);
CREATE INDEX IX_items_product ON dw.fact_order_items (product_id) INCLUDE (is_valid_sale, price);
GO

SELECT 'dim_date' AS table_name, COUNT(*) AS row_count FROM dw.dim_date
UNION ALL SELECT 'dim_customer', COUNT(*) FROM dw.dim_customer
UNION ALL SELECT 'dim_product', COUNT(*) FROM dw.dim_product
UNION ALL SELECT 'dim_seller', COUNT(*) FROM dw.dim_seller
UNION ALL SELECT 'fact_orders', COUNT(*) FROM dw.fact_orders
UNION ALL SELECT 'fact_order_items', COUNT(*) FROM dw.fact_order_items;
GO
