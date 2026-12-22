/* 01 - Create the database, the schemas and the raw tables.
   Raw tables keep every column as text. Types are fixed later, in 02_build_model.sql.
   Safe to run again: raw tables are dropped and created again. */

IF DB_ID('OlistPortfolio') IS NULL
    CREATE DATABASE OlistPortfolio;
GO
USE OlistPortfolio;
GO
IF SCHEMA_ID('raw') IS NULL EXEC('CREATE SCHEMA raw');
GO
IF SCHEMA_ID('dw') IS NULL EXEC('CREATE SCHEMA dw');
GO

DROP TABLE IF EXISTS raw.customers, raw.orders, raw.order_items, raw.order_payments,
                     raw.order_reviews, raw.products, raw.sellers, raw.category_translation;
GO

CREATE TABLE raw.customers (
    customer_id               NVARCHAR(50),
    customer_unique_id        NVARCHAR(50),
    customer_zip_code_prefix  NVARCHAR(20),
    customer_city             NVARCHAR(100),
    customer_state            NVARCHAR(10)
);

CREATE TABLE raw.orders (
    order_id                       NVARCHAR(50),
    customer_id                    NVARCHAR(50),
    order_status                   NVARCHAR(20),
    order_purchase_timestamp       NVARCHAR(30),
    order_approved_at              NVARCHAR(30),
    order_delivered_carrier_date   NVARCHAR(30),
    order_delivered_customer_date  NVARCHAR(30),
    order_estimated_delivery_date  NVARCHAR(30)
);

CREATE TABLE raw.order_items (
    order_id             NVARCHAR(50),
    order_item_id        NVARCHAR(10),
    product_id           NVARCHAR(50),
    seller_id            NVARCHAR(50),
    shipping_limit_date  NVARCHAR(30),
    price                NVARCHAR(20),
    freight_value        NVARCHAR(20)
);

CREATE TABLE raw.order_payments (
    order_id              NVARCHAR(50),
    payment_sequential    NVARCHAR(10),
    payment_type          NVARCHAR(30),
    payment_installments  NVARCHAR(10),
    payment_value         NVARCHAR(20)
);

CREATE TABLE raw.order_reviews (
    review_id                NVARCHAR(50),
    order_id                 NVARCHAR(50),
    review_score             NVARCHAR(10),
    review_comment_title     NVARCHAR(200),
    review_comment_message   NVARCHAR(1000),
    review_creation_date     NVARCHAR(30),
    review_answer_timestamp  NVARCHAR(30)
);

/* "lenght" is a spelling mistake in the original files. It is kept so the columns match. */
CREATE TABLE raw.products (
    product_id                  NVARCHAR(50),
    product_category_name       NVARCHAR(100),
    product_name_lenght         NVARCHAR(10),
    product_description_lenght  NVARCHAR(10),
    product_photos_qty          NVARCHAR(10),
    product_weight_g            NVARCHAR(10),
    product_length_cm           NVARCHAR(10),
    product_height_cm           NVARCHAR(10),
    product_width_cm            NVARCHAR(10)
);

CREATE TABLE raw.sellers (
    seller_id               NVARCHAR(50),
    seller_zip_code_prefix  NVARCHAR(20),
    seller_city             NVARCHAR(100),
    seller_state            NVARCHAR(10)
);

CREATE TABLE raw.category_translation (
    product_category_name          NVARCHAR(100),
    product_category_name_english  NVARCHAR(100)
);
GO
PRINT 'Database, schemas and raw tables are ready. Next: run python/01_load_raw_data.py';
GO
