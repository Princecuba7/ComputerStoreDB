USE ComputerStoreDB;
GO

-- TEST 1: procedure. Emma Schmidt buys 2 keyboards
EXEC PlaceOrder @customer_id = 6, @product_id = 12, @quantity = 2;
GO
SELECT * FROM vw_OrderSummary WHERE order_id = 9;
SELECT name, stock FROM Products WHERE product_id = 12;
GO

-- TEST 2: procedure fails on purpose (only 5 gaming PCs in stock)
EXEC PlaceOrder @customer_id = 1, @product_id = 6, @quantity = 100;
GO

-- TEST 3: function
SELECT dbo.GetCustomerTotal(1) AS jonas_total, dbo.GetCustomerTotal(6) AS emma_total;
GO

-- TEST 4: trigger. Change a price and change it back
UPDATE Products SET price = 899.99 WHERE sku = 'LP-HP-ENVY15';
UPDATE Products SET price = 949.99 WHERE sku = 'LP-HP-ENVY15';
SELECT * FROM ActivityLog;
GO

-- TEST 5: manual transaction with ROLLBACK (nothing is saved)
BEGIN TRANSACTION;
UPDATE Products SET stock = stock - 5 WHERE sku = 'PR-LOG-MXM3';
SELECT sku, stock AS stock_inside_transaction FROM Products WHERE sku = 'PR-LOG-MXM3';
ROLLBACK TRANSACTION;
SELECT sku, stock AS stock_after_rollback FROM Products WHERE sku = 'PR-LOG-MXM3';
GO

-- TEST 6: manual transaction with COMMIT (change is saved)
BEGIN TRANSACTION;
UPDATE Products SET stock = stock + 5 WHERE sku = 'NW-ASUS-AX58';
COMMIT TRANSACTION;
SELECT sku, stock AS stock_after_commit FROM Products WHERE sku = 'NW-ASUS-AX58';
GO