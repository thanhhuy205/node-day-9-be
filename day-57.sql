-- BÀI 1: Tính tổng doanh thu của hệ thống 

-- 1) thêm cột unit_price
ALTER TABLE order_items
ADD COLUMN unit_price DECIMAL(10,2) NULL AFTER product_id;

-- 2) điền unit_price 
UPDATE order_items oi
JOIN products p ON p.id = oi.product_id
SET oi.unit_price = p.current_price
WHERE oi.unit_price IS NULL;

-- 3) NOT NULL để đảm bảo dữ liệu tương lai
ALTER TABLE order_items
MODIFY COLUMN unit_price DECIMAL(10,2) NOT NULL;

-- 4) Query tính tổng doanh thu hệ thống
SELECT
  SUM(oi.quantity * oi.unit_price) AS total_revenue
FROM orders o
JOIN order_items oi ON oi.order_id = o.id
WHERE o.status = 'completed';


-- BÀI 2: Top 5 khách hàng chi tiêu nhiều nhất trong tháng 1/2026

SELECT u.id, u.full_name AS customer_name, SUM(oi.quantity * oi.unit_price) AS total_spent FROM users u JOIN orders o ON o.user_id = u.id 
JOIN order_items oi ON oi.order_id = o.id WHERE o.status = 'completed' AND o.order_date >= '2026-01-01' AND o.order_date < '2026-02-01' 
GROUP BY u.id, u.full_name ORDER BY total_spent DESC LIMIT 5;



-- BÀI 3: Top 5 user có số lượng bình luận nhiều nhất trong tháng 1/2026
SELECT u.id, u.full_name AS user_name, COUNT(c.id) AS comment_count FROM users u JOIN comments c ON c.user_id = u.id 
WHERE c.created_at >= '2026-01-01' AND c.created_at < '2026-02-01' 
GROUP BY u.id, u.full_name ORDER BY comment_count DESC LIMIT 5;


-- BÀI 4: Tất cả sản phẩm kèm số lượng bình luận 
SELECT p.id, p.name AS product_name, p.current_price, COALESCE(COUNT(c.id), 0) AS comment_count FROM products p 
LEFT JOIN comments c ON c.product_id = p.id GROUP BY p.id, p.name, p.current_price ORDER BY comment_count DESC, p.id ASC;



-- BÀI 5: Khách hàng có tổng chi tiêu > mức chi tiêu trung bình
-- Chỉ tính tháng 1/2026, status = completed
-- Hiển thị: ID, tên, tổng chi tiêu, mức trung bình
SELECT t.user_id AS id, t.full_name AS customer_name, t.total_spent, avg_tbl.avg_spent FROM 
(
  SELECT u.id AS user_id, u.full_name, SUM(oi.quantity * oi.unit_price) AS total_spent 
  FROM users u 
  JOIN orders o ON o.user_id = u.id 
  JOIN order_items oi ON oi.order_id = o.id 
  WHERE o.status = 'completed' 
  AND o.order_date >= '2026-01-01' AND o.order_date < '2026-02-01' 
  GROUP BY u.id, u.full_name 
) AS t JOIN 
( 
  SELECT AVG(x.total_spent) AS avg_spent FROM 
  ( 
      SELECT o.user_id, SUM(oi.quantity * oi.unit_price) AS total_spent 
      FROM orders o 
      JOIN order_items oi ON oi.order_id = o.id 
      WHERE o.status = 'completed' AND o.order_date >= '2026-01-01' AND o.order_date < '2026-02-01' GROUP BY o.user_id 
  ) AS x      
) AS avg_tbl 
WHERE t.total_spent > avg_tbl.avg_spent 
ORDER BY t.total_spent DESC;



-- BÀI 6: Với mỗi danh mục, tìm sản phẩm có tổng số lượng bán ra nhiều nhất
-- (tính trên các đơn completed, toàn thời gian)
-- Hiển thị: Danh mục, tên sản phẩm, tổng số lượng đã bán
SELECT s.category, s.product_name, s.total_qty_sold FROM 
( 
   SELECT p.category, p.id AS product_id, p.name AS product_name, SUM(oi.quantity) AS total_qty_sold 
   FROM products p 
   JOIN order_items oi ON oi.product_id = p.id 
   JOIN orders o ON o.id = oi.order_id 
   WHERE o.status = 'completed' GROUP BY p.category, p.id, p.name 
) AS s 
JOIN ( 
  SELECT category, MAX(total_qty_sold) AS max_qty FROM ( SELECT p.category, p.id, SUM(oi.quantity) AS total_qty_sold 
  FROM products p JOIN order_items oi ON oi.product_id = p.id    
  JOIN orders o ON o.id = oi.order_id 
  WHERE o.status = 'completed' GROUP BY p.category, p.id ) AS t GROUP BY category ) m 
  ON m.category = s.category AND m.max_qty = s.total_qty_sold ORDER BY s.category, s.product_id;



-- BÀI 7: Báo cáo tổng hợp cho từng khách hàng (tháng 1/2026)
SELECT u.full_name AS customer_name, 
COALESCE(o_sum.total_orders, 0) AS total_orders, 
COALESCE(o_sum.total_spent, 0) AS total_spent, 
COALESCE(c_sum.comment_count, 0) AS comment_count, 
COALESCE(o_sum.total_spent / NULLIF(o_sum.total_orders, 0), 0) AS avg_order_value 
FROM users u LEFT JOIN 
( 
  SELECT o.user_id, COUNT(DISTINCT o.id) AS total_orders, 
  SUM(oi.quantity * oi.unit_price) AS total_spent 
  FROM orders o JOIN order_items oi 
  ON oi.order_id = o.id 
  WHERE o.status = 'completed' AND o.order_date >= '2026-01-01' 
  AND o.order_date < '2026-02-01' 
  GROUP BY o.user_id ) o_sum 
  ON o_sum.user_id = u.id 
LEFT JOIN 
( 
  ELECT c.user_id, COUNT(*) AS comment_count 
  FROM comments c 
  WHERE c.created_at >= '2026-01-01' AND c.created_at < '2026-02-01' 
  GROUP BY c.user_id 
) c_sum 
ON c_sum.user_id = u.id ORDER BY total_spent DESC, u.id ASC;

-- BÀI 8: Tìm các sản phẩm chưa từng được bán
SELECT p.id, p.name AS product_name, p.current_price, p.category 
FROM products p LEFT JOIN order_items oi ON oi.product_id = p.id 
WHERE oi.id IS NULL ORDER BY p.id;

-- BÀI 9: Tính doanh thu theo từng tháng (12/2025 và 1/2026)
SELECT DATE_FORMAT(o.order_date, '%m/%Y') AS month_year, SUM(oi.quantity * oi.unit_price) AS total_revenue, 
COUNT(DISTINCT o.id) AS total_orders, SUM(oi.quantity * oi.unit_price) / NULLIF(COUNT(DISTINCT o.id), 0) AS avg_order_value 
FROM orders o JOIN order_items oi ON oi.order_id = o.id 
WHERE o.status = 'completed' AND o.order_date >= '2025-12-01' 
AND o.order_date < '2026-02-01' 
GROUP BY DATE_FORMAT(o.order_date, '%Y-%m'), DATE_FORMAT(o.order_date, '%m/%Y') 
ORDER BY DATE_FORMAT(o.order_date, '%Y-%m') ASC;

-- BÀI 10: Tìm khách hàng trung thành
SELECT u.full_name AS customer_name, COUNT(DISTINCT o.id) AS total_orders, SUM(oi.quantity * oi.unit_price) 
AS total_spent FROM users u 
JOIN orders o ON o.user_id = u.id 
JOIN order_items oi ON oi.order_id = o.id 
WHERE o.status = 'completed' AND o.order_date >= '2026-01-01' AND o.order_date < '2026-02-01' 
GROUP BY u.id, u.full_name 
HAVING COUNT(DISTINCT o.id) >= 2 AND SUM(oi.quantity * oi.unit_price) >= 30000000 
ORDER BY total_spent DESC;

