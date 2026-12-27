-- Учебные данные интернет-магазина (PostgreSQL)
-- Запусти этот скрипт один раз, затем запускай запросы из sql/sales_analysis.sql

CREATE TABLE customers (customer TEXT PRIMARY KEY, segment TEXT, reg_date DATE);
CREATE TABLE products  (product TEXT PRIMARY KEY, supplier TEXT, cost NUMERIC);
CREATE TABLE orders (
  order_id INT PRIMARY KEY, customer TEXT, city TEXT, category TEXT,
  product TEXT, price NUMERIC, quantity INT, status TEXT, order_date DATE
);

INSERT INTO customers VALUES
 ('Jonas','Retail','2025-11-01'), ('Ruta','Retail','2025-11-15'),
 ('Tomas','Business','2025-10-20'), ('Egle','Business','2025-12-01'),
 ('Mantas','Retail','2025-12-10'), ('Ona','Retail','2026-01-05');

INSERT INTO products VALUES
 ('Green tea','Aroma',3), ('Black tea','Aroma',3.5), ('Herbal tea','Aroma',2.8),
 ('Espresso','BeanCo',4), ('Latte','BeanCo',5),
 ('Cookies','SweetLT',2), ('Chocolate','SweetLT',2.5), ('Granola','SweetLT',3);

INSERT INTO orders VALUES
 (1,'Jonas','Vilnius','Tea','Green tea',6,20,'delivered','2025-12-05'),
 (2,'Ruta','Kaunas','Coffee','Latte',9,15,'delivered','2025-12-18'),
 (3,'Jonas','Vilnius','Coffee','Espresso',7,25,'delivered','2026-01-04'),
 (4,'Tomas','Klaipeda','Snacks','Cookies',4,60,'delivered','2026-01-10'),
 (5,'Egle','Visaginas','Tea','Black tea',6.5,30,'delivered','2026-01-15'),
 (6,'Mantas','Kaunas','Snacks','Chocolate',5,40,'cancelled','2026-01-22'),
 (7,'Ruta','Kaunas','Tea','Herbal tea',5.5,20,'delivered','2026-01-28'),
 (8,'Jonas','Vilnius','Tea','Green tea',6,35,'delivered','2026-02-03'),
 (9,'Tomas','Klaipeda','Coffee','Latte',9,40,'delivered','2026-02-09'),
 (10,'Egle','Visaginas','Snacks','Granola',6,30,'delivered','2026-02-14'),
 (11,'Mantas','Kaunas','Coffee','Espresso',7,18,'delivered','2026-02-20'),
 (12,'Ruta','Kaunas','Snacks','Cookies',4,50,'cancelled','2026-02-25'),
 (13,'Jonas','Vilnius','Snacks','Chocolate',5,45,'delivered','2026-03-02'),
 (14,'Tomas','Klaipeda','Tea','Black tea',6.5,55,'delivered','2026-03-08'),
 (15,'Egle','Visaginas','Coffee','Latte',9,22,'delivered','2026-03-12'),
 (16,'Mantas','Kaunas','Tea','Green tea',6,28,'delivered','2026-03-19'),
 (17,'Ruta','Kaunas','Coffee','Espresso',7,33,'delivered','2026-03-27'),
 (18,'Jonas','Vilnius','Coffee','Latte',9,30,'delivered','2026-04-05'),
 (19,'Tomas','Klaipeda','Snacks','Granola',6,48,'delivered','2026-04-11'),
 (20,'Egle','Visaginas','Tea','Herbal tea',5.5,25,'cancelled','2026-04-16'),
 (21,'Mantas','Kaunas','Snacks','Cookies',4,70,'delivered','2026-04-21'),
 (22,'Ruta','Kaunas',NULL,'Green tea',6,10,'delivered','2026-04-24'),
 (23,'Jonas','Vilnius','Tea','Black tea',6.5,40,'delivered','2026-04-29'),
 (24,'Tomas','Klaipeda','Coffee','Espresso',7,36,'delivered','2026-04-30');
