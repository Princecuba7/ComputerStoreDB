USE ComputerStoreDB;
GO

-- CLEAN START
DROP VIEW IF EXISTS vw_OrderSummary;
DROP PROCEDURE IF EXISTS PlaceOrder;
DROP FUNCTION IF EXISTS dbo.GetCustomerTotal;
DROP TRIGGER IF EXISTS trg_Products_PriceLog;
GO

-- ================= PART 3: DATA RETRIEVAL =================

-- Q1: aggregates (COUNT, AVG, SUM) + GROUP BY + ORDER BY descending
SELECT c.name                            AS category,
       COUNT(p.product_id)               AS products,
       CAST(AVG(p.price) AS DECIMAL(10,2)) AS avg_price,
       SUM(p.stock)                      AS total_stock
FROM Categories c
JOIN Products p ON p.category_id = c.category_id
GROUP BY c.name
ORDER BY avg_price DESC;

-- Q2: aggregates over all orders (COUNT, SUM, AVG, MIN, MAX)
SELECT COUNT(*)                                  AS orders,
       SUM(total_amount)                         AS revenue,
       CAST(AVG(total_amount) AS DECIMAL(10,2))  AS avg_order,
       MIN(total_amount)                         AS smallest_order,
       MAX(total_amount)                         AS biggest_order
FROM Orders;

-- Q3: pagination with OFFSET / FETCH NEXT (5 products per page, dearest first)
SELECT name, price FROM Products
ORDER BY price DESC
OFFSET 0 ROWS FETCH NEXT 5 ROWS ONLY;      -- page 1

SELECT name, price FROM Products
ORDER BY price DESC
OFFSET 5 ROWS FETCH NEXT 5 ROWS ONLY;      -- page 2

-- Q4: TOP + GROUP BY + ORDER BY descending (3 best customers)
SELECT TOP 3
       c.first_name + ' ' + c.last_name AS customer,
       COUNT(o.order_id)                AS orders,
       SUM(o.total_amount)              AS total_spent
FROM Customers c
JOIN Orders o ON o.customer_id = c.customer_id
GROUP BY c.first_name, c.last_name
ORDER BY total_spent DESC;

-- Q5: ORDER BY ascending (city A-Z, then last name A-Z)
SELECT city, last_name, first_name
FROM Customers
ORDER BY city ASC, last_name ASC;
GO

-- ================= PART 4: TABLE JOINS =================

-- J1: INNER JOIN (2 tables)
SELECT p.name AS product, p.price, c.name AS category
FROM Products p
INNER JOIN Categories c ON c.category_id = p.category_id
ORDER BY c.name, p.name;

-- J2: LEFT JOIN (customers who never ordered)
SELECT c.first_name, c.last_name, o.order_id
FROM Customers c
LEFT JOIN Orders o ON o.customer_id = c.customer_id
WHERE o.order_id IS NULL;

-- J3: RIGHT JOIN (every product, with its number of reviews, 0 if none)
SELECT p.name AS product, COUNT(r.review_id) AS reviews
FROM Reviews r
RIGHT JOIN Products p ON p.product_id = r.product_id
GROUP BY p.name
ORDER BY reviews DESC, p.name;

-- J4: join THREE tables (product + category + brand)
SELECT p.name AS product, c.name AS category, b.name AS brand, p.price
FROM Products p
JOIN Categories c ON c.category_id = p.category_id
JOIN Brands b     ON b.brand_id    = p.brand_id
ORDER BY b.name, p.name;

-- J5: more complex, four tables (who bought what)
SELECT o.order_id,
       c.first_name + ' ' + c.last_name AS customer,
       p.name                            AS product,
       oi.quantity,
       oi.quantity * oi.unit_price       AS line_total
FROM Orders o
JOIN Customers c   ON c.customer_id = o.customer_id
JOIN OrderItems oi ON oi.order_id   = o.order_id
JOIN Products p    ON p.product_id  = oi.product_id
ORDER BY o.order_id, p.name;
GO

-- VIEW combining 3 tables (Orders + Customers + OrderItems)
CREATE VIEW vw_OrderSummary AS
SELECT o.order_id,
       c.first_name + ' ' + c.last_name       AS customer,
       o.order_date,
       o.status,
       SUM(oi.quantity)                       AS items,
       SUM(oi.quantity * oi.unit_price)       AS total
FROM Orders o
JOIN Customers c   ON c.customer_id = o.customer_id
JOIN OrderItems oi ON oi.order_id   = o.order_id
GROUP BY o.order_id, c.first_name, c.last_name, o.order_date, o.status;
GO

SELECT * FROM vw_OrderSummary ORDER BY order_id;
GO

-- ================= PART 5: PROCEDURE / FUNCTION / TRIGGER / TRANSACTION =================

-- STORED PROCEDURE (uses a manual transaction inside)
CREATE PROCEDURE PlaceOrder
    @customer_id INT,
    @product_id  INT,
    @quantity    INT
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        BEGIN TRANSACTION;
        DECLARE @stock INT, @price DECIMAL(10,2), @order_id INT;

        SELECT @stock = stock, @price = price
        FROM Products WITH (UPDLOCK, ROWLOCK)
        WHERE product_id = @product_id AND is_active = 1;

        IF @stock IS NULL THROW 50001, 'Product not found or not active.', 1;
        IF @stock < @quantity THROW 50002, 'Not enough stock.', 1;
        IF NOT EXISTS (SELECT 1 FROM Customers WHERE customer_id = @customer_id)
            THROW 50003, 'Customer not found.', 1;

        INSERT INTO Orders (customer_id, status) VALUES (@customer_id, 'Pending');
        SET @order_id = SCOPE_IDENTITY();

        INSERT INTO OrderItems (order_id, product_id, quantity, unit_price)
        VALUES (@order_id, @product_id, @quantity, @price);

        UPDATE Products SET stock = stock - @quantity WHERE product_id = @product_id;
        UPDATE Orders   SET total_amount = @quantity * @price WHERE order_id = @order_id;

        COMMIT TRANSACTION;
        SELECT @order_id AS new_order_id;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- FUNCTION: how much a customer has spent (cancelled orders do not count)
CREATE FUNCTION dbo.GetCustomerTotal (@customer_id INT)
RETURNS DECIMAL(12,2)
AS
BEGIN
    RETURN ISNULL((SELECT SUM(total_amount)
                   FROM Orders
                   WHERE customer_id = @customer_id AND status <> 'Cancelled'), 0);
END;
GO

-- TRIGGER: write every price change into ActivityLog
CREATE TRIGGER trg_Products_PriceLog
ON Products
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO ActivityLog (action)
    SELECT CONCAT('Product ', i.product_id, ': price ', d.price, ' -> ', i.price)
    FROM inserted i
    JOIN deleted d ON d.product_id = i.product_id
    WHERE d.price <> i.price;
END;
GO