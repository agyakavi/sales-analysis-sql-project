-- Анализ продаж интернет-магазина (PostgreSQL)
-- Таблицы: orders, customers, products
-- Выручка = price * quantity, считается только по заказам со статусом 'delivered'


-- 1. Общая картина бизнеса
-- Вопрос: сколько заказов, какая выручка, средний чек и доля отменённых заказов?
-- Приём: агрегатные функции, CASE, NULLIF, доля в процентах
SELECT MIN(order_date) AS first_order,
       MAX(order_date) AS last_order,
       COUNT(*) AS total_orders,
       SUM(CASE WHEN status = 'delivered' THEN price*quantity ELSE 0 END) AS revenue,
       ROUND(AVG(CASE WHEN status = 'delivered' THEN price*quantity END), 2) AS avg_check,
       ROUND(COUNT(CASE WHEN status = 'cancelled' THEN 1 END) * 100.0
             / NULLIF(COUNT(*), 0), 2) AS cancelled_rate_pct
FROM orders;


-- 2. Динамика выручки по месяцам
-- Вопрос: как растёт выручка по месяцам и каков прирост к предыдущему месяцу?
-- Приём: CTE (WITH), оконная функция LAG, рост в процентах
WITH month_revenue AS (
    SELECT DATE_TRUNC('month', order_date)::date AS month,
           SUM(price * quantity) AS revenue
    FROM orders
    WHERE status = 'delivered'
    GROUP BY DATE_TRUNC('month', order_date)::date
),
prev_month_revenue AS (
    SELECT month,
           revenue,
           LAG(revenue) OVER (ORDER BY month) AS prev_month_rev
    FROM month_revenue
)
SELECT month,
       prev_month_rev,
       revenue,
       ROUND(100.0 * (revenue - prev_month_rev) / NULLIF(prev_month_rev, 0), 2) AS pct_rev
FROM prev_month_revenue
ORDER BY month;


-- 3. Накопленная выручка
-- Вопрос: как накапливается выручка от месяца к месяцу с начала периода?
-- Приём: CTE (WITH), оконная функция SUM OVER (с ORDER BY и без него), накопленная доля в процентах
WITH revenue_sum AS (
    SELECT SUM(price*quantity) AS revenue,
           DATE_TRUNC('month', order_date)::date AS month
    FROM orders
    WHERE status = 'delivered'
    GROUP BY DATE_TRUNC('month', order_date)::date
)
SELECT month,
       revenue,
       SUM(revenue) OVER (ORDER BY month) AS running_rev,
       ROUND(100.0 * SUM(revenue) OVER (ORDER BY month)
             / NULLIF(SUM(revenue) OVER (), 0), 2) AS total_rev_pct
FROM revenue_sum
ORDER BY month;


-- 4. Выручка по городам
-- Вопрос: какие города приносят больше всего выручки?
-- Приём: подзапрос для общего итога, доля в процентах
SELECT city,
       SUM(price*quantity) AS revenue,
       COUNT(order_id) AS orders_number,
       ROUND(100.0 * SUM(price*quantity) / NULLIF(
           (SELECT SUM(price*quantity)
            FROM orders
            WHERE status = 'delivered'), 0), 2) AS city_pct
FROM orders
WHERE status = 'delivered'
GROUP BY city
ORDER BY revenue DESC;


-- 5. Топ-3 категории по выручке
-- Вопрос: какие 3 категории приносят наибольшую выручку?
-- Приём: CTE (WITH), DENSE_RANK, доля от общего итога (итог считается до фильтра по месту)
WITH cat_rev AS (
    SELECT COALESCE(category, 'Без категории') AS category,
           SUM(price * quantity) AS revenue,
           COUNT(order_id) AS orders_number
    FROM orders
    WHERE status = 'delivered'
    GROUP BY category
),
ranked_cat AS (
    SELECT category,
           revenue,
           orders_number,
           SUM(revenue) OVER () AS total_revenue,
           DENSE_RANK() OVER (ORDER BY revenue DESC) AS category_number
    FROM cat_rev
)
SELECT category,
       revenue,
       ROUND(100.0 * revenue / NULLIF(total_revenue, 0), 2) AS procent_category,
       orders_number,
       category_number
FROM ranked_cat
WHERE category_number <= 3;


-- 6. Топ-3 товара в каждой категории
-- Вопрос: какие 3 товара с наибольшей выручкой в каждой категории?
-- Приём: CTE (WITH), DENSE_RANK с PARTITION BY, доля товара внутри категории
WITH prod_rev AS (
    SELECT COALESCE(category, 'Без категории') AS category,
           product,
           SUM(price * quantity) AS revenue
    FROM orders
    WHERE status = 'delivered'
    GROUP BY COALESCE(category, 'Без категории'), product
),
ranked_prod AS (
    SELECT category,
           product,
           revenue,
           ROUND(100.0 * revenue / NULLIF(SUM(revenue) OVER (PARTITION BY category), 0), 2) AS procent_category,
           DENSE_RANK() OVER (PARTITION BY category ORDER BY revenue DESC) AS prod_rank
    FROM prod_rev
)
SELECT category, product, revenue, procent_category, prod_rank
FROM ranked_prod
WHERE prod_rank <= 3
ORDER BY category, prod_rank;


-- 7. Доля топ-5 товаров в общей выручке
-- Вопрос: какую долю общей выручки дают 5 товаров с наибольшей выручкой?
-- Приём: оконная функция SUM OVER поверх агрегата (окно считается до LIMIT)
SELECT product,
       SUM(price*quantity) AS revenue,
       ROUND(100.0 * SUM(price*quantity)
             / NULLIF(SUM(SUM(price*quantity)) OVER (), 0), 2) AS pct_revenue
FROM orders
WHERE status = 'delivered'
GROUP BY product
ORDER BY revenue DESC
LIMIT 5;


-- 8. Выручка по сегментам клиентов
-- Вопрос: какой сегмент клиентов приносит больше выручки?
-- Приём: LEFT JOIN, оконная функция SUM OVER для доли, число клиентов и заказов в сегменте
SELECT COALESCE(c.segment, 'Без сегмента') AS segment,
       SUM(o.price * o.quantity) AS revenue,
       COUNT(DISTINCT o.customer) AS customer_number,
       COUNT(DISTINCT o.order_id) AS order_number,
       ROUND(100.0 * SUM(o.price * o.quantity)
             / NULLIF(SUM(SUM(o.price * o.quantity)) OVER (), 0), 2) AS segment_procent
FROM orders o
LEFT JOIN customers c ON o.customer = c.customer
WHERE o.status = 'delivered'
GROUP BY COALESCE(c.segment, 'Без сегмента')
ORDER BY revenue DESC;


-- 9. Топ-5 клиентов по выручке
-- Вопрос: какие 5 клиентов приносят больше всего выручки и какую долю это составляет?
-- Приём: CTE (WITH), общий итог окном до LIMIT, накопленная доля
WITH clients AS (
    SELECT customer,
           SUM(price*quantity) AS revenue,
           SUM(SUM(price*quantity)) OVER () AS total_revenue
    FROM orders
    WHERE status = 'delivered'
    GROUP BY customer
)
SELECT customer,
       revenue,
       ROUND(100.0 * revenue / NULLIF(total_revenue, 0), 2) AS pct_revenue,
       SUM(ROUND(100.0 * revenue / NULLIF(total_revenue, 0), 2)) OVER (ORDER BY revenue DESC) AS revenue_growth
FROM clients
ORDER BY revenue DESC
LIMIT 5;


-- 10. Клиенты без выполненных заказов
-- Вопрос: есть ли клиенты без выполненных заказов (отменённые не считаются) и сколько их?
-- Приём: подзапрос NOT IN, защита от NULL, FILTER для подсчёта

-- 10а. Список таких клиентов
SELECT c.customer
FROM customers c
WHERE c.customer NOT IN (SELECT o.customer
                         FROM orders o
                         WHERE o.status = 'delivered'
                           AND o.customer IS NOT NULL);

-- 10б. Сколько их и сколько клиентов всего
SELECT COUNT(*) FILTER (WHERE c.customer NOT IN (SELECT o.customer
                                                 FROM orders o
                                                 WHERE o.status = 'delivered'
                                                   AND o.customer IS NOT NULL)) AS no_delivered,
       COUNT(*) AS total_customers
FROM customers c;
