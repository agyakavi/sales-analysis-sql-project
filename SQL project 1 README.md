# Анализ продаж интернет-магазина (SQL)

## О проекте

Учебный проект по SQL (PostgreSQL). На данных небольшого интернет-магазина (24 заказа, из них 21 выполнен; период с 5 декабря 2025 по 30 апреля 2026; три таблицы: `orders`, `customers`, `products`) отвечаю на 10 бизнес-вопросов: общая картина, динамика выручки, структура по городам, категориям, товарам, сегментам и клиентам, клиенты без покупок.

К каждому запросу даны вывод и оговорка о том, что данные позволяют утверждать. Данные учебные.

## Данные

```
customers                orders                         products
┌────────────┐          ┌──────────────────┐          ┌────────────┐
│ customer ◄─┼──────────┤ customer         │          │ product  ◄─┼─┐
│ segment    │          │ order_id         │          │ supplier   │ │
│ reg_date   │          │ city, category   │          │ cost       │ │
└────────────┘          │ product ─────────┼──────────┴────────────┘ │
                        │ price, quantity  │ ◄───────────────────────┘
                        │ status           │
                        │ order_date       │
                        └──────────────────┘
```

- `orders` (order_id, customer, city, category, product, price, quantity, status, order_date): заказы, статусы `delivered` и `cancelled`.
- `customers` (customer, segment, reg_date): клиенты и их сегменты.
- `products` (product, supplier, cost): товары, поставщики, себестоимость.

Выручка = `price * quantity`. Выручка и средний чек считаются только по заказам со статусом `delivered`.

## Вопросы и выводы

### 1. Какова общая картина бизнеса: число заказов, выручка, средний чек, доля отменённых заказов?

**Приём:** агрегатные функции, `CASE`, `NULLIF`, доля в процентах.

```sql
SELECT MIN(order_date) AS first_order,
       MAX(order_date) AS last_order,
       COUNT(*) AS total_orders,
       SUM(CASE WHEN status = 'delivered' THEN price*quantity ELSE 0 END) AS revenue,
       ROUND(AVG(CASE WHEN status = 'delivered' THEN price*quantity END), 2) AS avg_check,
       ROUND(COUNT(CASE WHEN status = 'cancelled' THEN 1 END) * 100.0
             / NULLIF(COUNT(*), 0), 2) AS cancelled_rate_pct
FROM orders;
```

| first_order | last_order | total_orders | revenue | avg_check | cancelled_rate_pct |
| --- | --- | --- | --- | --- | --- |
| 2025-12-05 | 2026-04-30 | 24 | 4440.5 | 211.45 | 12.50 |

**Что видим:** За период с 5 декабря 2025 по 30 апреля 2026 принято 24 заказа, выручка по выполненным заказам 4440,5, средний чек 211. Отменено 12,5 % заказов (3 из 24).

**Почему важно:** Каждый восьмой заказ не доходит до клиента. Нужно понять, в каких городах и категориях отмен больше всего.

**Оговорка:** Данные начинаются с 5 декабря, поэтому декабрь неполный. Выручка и средний чек посчитаны только по статусу `delivered`.

### 2. Как растёт выручка по месяцам и каков прирост к предыдущему месяцу?

**Приём:** CTE (`WITH`) для группировки по месяцам, оконная функция `LAG` для расчёта роста в процентах.

```sql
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
```

| month | prev_month_rev | revenue | pct_rev |
| --- | --- | --- | --- |
| 2025-12-01 | null | 255 | null |
| 2026-01-01 | 255 | 720.0 | 182.35 |
| 2026-02-01 | 720.0 | 876 | 21.67 |
| 2026-03-01 | 876 | 1179.5 | 34.65 |
| 2026-04-01 | 1179.5 | 1410.0 | 19.54 |

**Что видим:** За период с 5 декабря 2025 по 30 апреля 2026 минимальная выручка получена за декабрь (255), максимальная за апрель (1410). Лучший месяц прироста: январь (выручка выросла на 182 % по сравнению с предыдущим месяцем), затем +22 % в феврале, +35 % в марте и +20 % в апреле.

**Почему важно:** Выручка растёт каждый месяц, самый сильный рост после декабря в марте. Скачок января стоит проверить.

**Оговорка:** Декабрь неполный (данные с 5 декабря), поэтому рост в январе частично завышен. Выручка посчитана только по `delivered`.

### 3. Как накапливается выручка от месяца к месяцу с начала периода?

**Приём:** CTE (`WITH`) для группировки по месяцам, оконная функция `SUM OVER` для накопленной доли в процентах.

```sql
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
```

| month | revenue | running_rev | total_rev_pct |
| --- | --- | --- | --- |
| 2025-12-01 | 255 | 255 | 5.74 |
| 2026-01-01 | 720.0 | 975.0 | 21.96 |
| 2026-02-01 | 876 | 1851.0 | 41.68 |
| 2026-03-01 | 1179.5 | 3030.5 | 68.25 |
| 2026-04-01 | 1410.0 | 4440.5 | 100.00 |

**Что видим:** К концу января накоплено 22 % выручки периода, к концу февраля 42 %, к концу марта 68 %. Доля отдельных месяцев растёт: 16 % в январе, 20 % в феврале, 27 % в марте и 32 % в апреле.

**Почему важно:** На март и апрель пришлось около 58 % выручки, хотя при ровных продажах было бы 40 %: выручка растёт от месяца к месяцу, основная часть получена в конце периода.

**Оговорка:** Декабрь неполный (данные с 5 декабря), поэтому его доля занижена. Темп роста неровный (+22 %, +35 %, +20 % в феврале–апреле). Выборка небольшая, 24 заказа. Выручка посчитана только по `delivered`.

### 4. Какие города приносят больше всего выручки?

**Приём:** подзапрос для общего итога, доля в процентах.

```sql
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
```

| city | revenue | orders_number | city_pct |
| --- | --- | --- | --- |
| Klaipeda | 1497.5 | 5 | 33.72 |
| Vilnius | 1260.0 | 6 | 28.38 |
| Kaunas | 1110.0 | 7 | 25.00 |
| Visaginas | 573.0 | 3 | 12.90 |

**Что видим:** Три города дают 87 % выручки: Klaipeda 34 %, Vilnius 28 %, Kaunas 25 %. Четвёртый город (Visaginas) даёт 13 %. Заказов в трёх крупных городах 5, 6 и 7 (в среднем 6), в четвёртом 3, вдвое меньше среднего. Средняя выручка на заказ около 215 в трёх городах и 191 в четвёртом (примерно на 11 % ниже).

**Почему важно:** Выручка не зависит от одного города: ни один не даёт больше 34 %. Четвёртый город отстаёт по числу заказов, а не по размеру заказа, отличие в среднем заказе небольшое. Стоит выяснить, почему там меньше заказов.

**Оговорка:** В четвёртом городе всего 3 заказа, выборка очень маленькая. Выручка посчитана только по `delivered`.

### 5. Какие 3 категории с наибольшей выручкой?

**Приём:** CTE (`WITH`) для группировки выручки по категориям и для ранга, `DENSE_RANK` для определения места, доля в процентах.

```sql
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
```

| category | revenue | procent_category | orders_number | category_number |
| --- | --- | --- | --- | --- |
| Coffee | 1747 | 39.34 | 8 | 1 |
| Tea | 1420.5 | 31.99 | 7 | 2 |
| Snacks | 1213 | 27.32 | 5 | 3 |

**Что видим:** Coffee даёт 39 % выручки (1747, 8 заказов), Tea 32 % (1420,5, 7 заказов), Snacks 27 % (1213, 5 заказов). Coffee опережает Tea на 7 п.п. (на 23 %), а Snacks на 12 п.п. (на 44 %). Заказы без категории дают 1,35 % выручки.

**Почему важно:** Ни одна категория не доминирует: лидер даёт 39 %, две остальные вместе 59 %. Snacks отстаёт по числу заказов (5 против 8 и 7), а не по размеру: средний заказ в Snacks самый крупный (около 243 против 218 в Coffee и 203 в Tea).

**Оговорка:** В данных три категории и один заказ без категории (60), поэтому топ-3 охватывает 98,65 % выручки. Выборка маленькая (21 выполненный заказ). Выручка посчитана только по `delivered`.

### 6. Какие 3 товара с наибольшей выручкой в каждой категории?

**Приём:** CTE (`WITH`) для группировки выручки по категориям и товарам, оконная функция `DENSE_RANK` с `PARTITION BY`, доля внутри категории.

```sql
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
```

| category | product | revenue | procent_category | prod_rank |
| --- | --- | --- | --- | --- |
| Coffee | Latte | 963 | 55.12 | 1 |
| Coffee | Espresso | 784 | 44.88 | 2 |
| Snacks | Cookies | 520 | 42.87 | 1 |
| Snacks | Granola | 468 | 38.58 | 2 |
| Snacks | Chocolate | 225 | 18.55 | 3 |
| Tea | Black tea | 812.5 | 57.20 | 1 |
| Tea | Green tea | 498 | 35.06 | 2 |
| Tea | Herbal tea | 110.0 | 7.74 | 3 |
| Без категории | Green tea | 60 | 100.00 | 1 |

**Что видим:**

- Coffee: Latte даёт 55 % выручки категории, Espresso 45 % (разрыв 10 п.п.).
- Snacks: Cookies 43 % и Granola 39 % вместе дают 81 %. Выручка Granola на 10 % ниже, чем у лидера, у Chocolate (19 %) на 57 % ниже.
- Tea: Black tea даёт 57 %, Green tea 35 % (в 1,6 раза меньше лидера), Herbal tea 8 % (в 7,4 раза меньше).

**Почему важно:** Tea сильнее всех зависит от одного товара: на Black tea приходится больше половины выручки категории. В Snacks две опоры из трёх, а Herbal tea почти не влияет на выручку категории. В Coffee всего два товара, поэтому деление между ними (55 % и 45 %) показывает баланс.

**Оговорка:** В каждой категории не больше трёх товаров, поэтому топ-3 показывает все. Выборка очень маленькая (21 выполненный заказ). Один заказ без категории (60) выведен отдельной строкой «Без категории». Выручка посчитана только по `delivered`.

### 7. Какую долю общей выручки дают 5 товаров с наибольшей выручкой?

**Приём:** оконная функция `SUM OVER` поверх агрегата для расчёта доли в процентах.

```sql
SELECT product,
       SUM(price*quantity) AS revenue,
       ROUND(100.0 * SUM(price*quantity)
             / NULLIF(SUM(SUM(price*quantity)) OVER (), 0), 2) AS pct_revenue
FROM orders
WHERE status = 'delivered'
GROUP BY product
ORDER BY revenue DESC
LIMIT 5;
```

| product | revenue | pct_revenue |
| --- | --- | --- |
| Latte | 963 | 21.69 |
| Black tea | 812.5 | 18.30 |
| Espresso | 784 | 17.66 |
| Green tea | 558 | 12.57 |
| Cookies | 520 | 11.71 |

**Что видим:** Пять товаров дают 82 % выручки. Три лидера: Latte (21,7 %), Black tea (18,3 %) и Espresso (17,7 %), вместе 57,6 % всей выручки. Два из них кофейные.

**Почему важно:** Три товара приносят больше половины выручки, а ещё два добавляют около четверти. Остальные товары вместе дают меньше пятой части.

**Оговорка:** Выручка Green tea (558) включает заказ без категории (60), поэтому в запросе 6 по этому товару в категории Tea указано 498. Выручка посчитана только по `delivered`.

### 8. Какой сегмент клиентов приносит больше выручки?

**Приём:** `LEFT JOIN` для соединения двух таблиц, оконная функция `SUM OVER` для расчёта доли в процентах.

```sql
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
```

| segment | revenue | customer_number | order_number | segment_procent |
| --- | --- | --- | --- | --- |
| Retail | 2370.0 | 3 | 13 | 53.37 |
| Business | 2070.5 | 2 | 8 | 46.63 |

**Что видим:** Retail даёт 53 % выручки при 60 % покупающих клиентов, Business 47 % при 40 %. Выручка на одного клиента у Business 1035, у Retail 790 (на 31 % больше). Средний заказ тоже крупнее: 259 против 182.

**Почему важно:** Сегменты почти равны по общей выручке (разрыв 6,7 п.п.), но Business приносит больше с каждого клиента и с каждого заказа. Для сегмента Business стоит проверить, как привлекать новых клиентов.

**Оговорка:** В сегментах 3 и 2 покупающих клиента, выборка очень маленькая. Клиенты без выполненных заказов в расчёт не входят. Выручка посчитана только по `delivered`.

### 9. Какие 5 клиентов приносят больше всего выручки и какую долю это составляет?

**Приём:** CTE (`WITH`) для расчёта выручки и общего итога, оконная функция `SUM OVER` (итог считается до `LIMIT`), накопленная доля в процентах.

```sql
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
```

| customer | revenue | pct_revenue | revenue_growth |
| --- | --- | --- | --- |
| Tomas | 1497.5 | 33.72 | 33.72 |
| Jonas | 1260.0 | 28.38 | 62.10 |
| Mantas | 574 | 12.93 | 75.03 |
| Egle | 573.0 | 12.90 | 87.93 |
| Ruta | 536.0 | 12.07 | 100.00 |

**Что видим:** В данных пять покупающих клиентов. Tomas (33,7 %) и Jonas (28,4 %) вместе дают 62,1 % выручки. Остальные три почти равны: Mantas 12,9 %, Egle 12,9 %, Ruta 12,1 %. Каждый из двух лидеров приносит в 2,2–2,8 раза больше, чем любой из остальных.

**Почему важно:** Выручка сконцентрирована у двух клиентов из пяти: потеря одного из них сократила бы её примерно на 28–34 %. Стоит заняться удержанием этих клиентов.

**Оговорка:** Клиентов с выполненными заказами всего пять, поэтому «топ-5» охватывает всех, а накопленная доля (столбец `revenue_growth`) заканчивается на 100 %. Выборка очень маленькая. Клиенты без выполненных заказов не входят в расчёт. Выручка посчитана только по `delivered`.

### 10. Есть ли клиенты без выполненных заказов (отменённые не считаются) и сколько их?

**Приём:** подзапрос `NOT IN`, защита от `NULL`, `FILTER` для подсчёта.

```sql
SELECT c.customer
FROM customers c
WHERE c.customer NOT IN (SELECT o.customer
                         FROM orders o
                         WHERE o.status = 'delivered'
                           AND o.customer IS NOT NULL);
```

| customer |
| --- |
| Ona |

```sql
SELECT COUNT(*) FILTER (WHERE c.customer NOT IN (SELECT o.customer
                                                 FROM orders o
                                                 WHERE o.status = 'delivered'
                                                   AND o.customer IS NOT NULL)) AS no_delivered,
       COUNT(*) AS total_customers
FROM customers c;
```

| no_delivered | total_customers |
| --- | --- |
| 1 | 6 |

**Что видим:** Из 6 зарегистрированных клиентов один (Ona) не совершила ни одного выполненного заказа, около 17 %.

**Почему важно:** Это зарегистрированный клиент, который ничего не купил: возможный резерв для возврата. Стоит выяснить, были ли у неё отменённые заказы или заказов не было совсем.

**Оговорка:** Клиентов в базе всего 6, выборка очень маленькая: один клиент это 17 %. Учитываются только выполненные заказы (`delivered`).

## Общие выводы

1. Выручка по выполненным заказам растёт от месяца к месяцу: от 255 в декабре (неполном) до 1410 в апреле. На март и апрель пришлось около 58 % выручки периода.
2. Каждый восьмой заказ (12,5 %) отменён.
3. Выручка не зависит от одного города (самый крупный даёт 34 %), но в Visaginas заказов вдвое меньше среднего по трём остальным.
4. Три категории дают от 27 до 39 % выручки каждая. Snacks отстаёт по числу заказов, а не по размеру заказа. В категории Tea больше половины выручки приходится на один товар (Black tea).
5. Среди клиентов выручка сконцентрирована: два клиента из пяти покупающих дают 62 %. Сегмент Business приносит больше выручки на одного клиента, чем Retail (1035 против 790). Один из шести зарегистрированных клиентов не совершил выполненных заказов.

Все выводы сделаны на небольшой учебной выборке (24 заказа), поэтому это наблюдения, а не доказанные закономерности.

## Использованные приёмы

- CTE (`WITH`), в том числе цепочки из двух CTE
- Оконные функции: `LAG`, `DENSE_RANK`, `SUM OVER` (с `PARTITION BY` и `ORDER BY` и без них), оконная функция поверх агрегата
- `CASE`, `FILTER`, `COALESCE`, `NULLIF`
- `LEFT JOIN`, подзапросы (скалярный и `NOT IN` с защитой от `NULL`)
- Группировка по датам (`DATE_TRUNC`), доли и приросты в процентах

## Как запустить

1. Открой [db<>fiddle](https://dbfiddle.uk) и выбери PostgreSQL.
2. Вставь содержимое файла `data/schema_and_data.sql` и запусти: создадутся таблицы с данными.
3. Запросы из файла `sql/sales_analysis.sql` запускай по одному.

## Файлы

- `README.md`: описание проекта, запросы, результаты и выводы
- `sql/sales_analysis.sql`: все 10 запросов с комментариями
- `data/schema_and_data.sql`: создание таблиц и учебные данные
