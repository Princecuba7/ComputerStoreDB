IF DB_ID('ComputerStoreDB') IS NULL CREATE DATABASE ComputerStoreDB;
GO
USE ComputerStoreDB;
GO

-- ================= CLEAN START (children first) =================
DROP TABLE IF EXISTS Reviews;
DROP TABLE IF EXISTS OrderItems;
DROP TABLE IF EXISTS Orders;
DROP TABLE IF EXISTS Products;
DROP TABLE IF EXISTS Customers;
DROP TABLE IF EXISTS Brands;
DROP TABLE IF EXISTS Categories;
DROP TABLE IF EXISTS ActivityLog;
GO

-- ================= PART 1: DATABASE DESIGN =================
CREATE TABLE Categories (
    category_id INT IDENTITY(1,1) PRIMARY KEY,
    name        VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE Brands (
    brand_id INT IDENTITY(1,1) PRIMARY KEY,
    name     VARCHAR(50) NOT NULL UNIQUE,
    country  VARCHAR(50)
);

CREATE TABLE Products (
    product_id  INT IDENTITY(1,1) PRIMARY KEY,
    sku         VARCHAR(20)   NOT NULL UNIQUE,
    name        NVARCHAR(150) NOT NULL,
    description NVARCHAR(500),
    price       DECIMAL(10,2) NOT NULL CHECK (price > 0),
    stock       INT           NOT NULL DEFAULT 0 CHECK (stock >= 0),
    is_active   BIT           NOT NULL DEFAULT 1,
    category_id INT           NOT NULL,
    brand_id    INT           NOT NULL,
    created_at  DATETIME      NOT NULL DEFAULT GETDATE(),
    CONSTRAINT FK_Products_Categories FOREIGN KEY (category_id) REFERENCES Categories(category_id),
    CONSTRAINT FK_Products_Brands     FOREIGN KEY (brand_id)    REFERENCES Brands(brand_id)
);

CREATE TABLE Customers (
    customer_id   INT IDENTITY(1,1) PRIMARY KEY,
    first_name    NVARCHAR(50)  NOT NULL,
    last_name     NVARCHAR(50)  NOT NULL,
    email         VARCHAR(100)  NOT NULL,
    phone         VARCHAR(20),
    city          NVARCHAR(50),
    registered_at DATETIME      NOT NULL DEFAULT GETDATE()
);

CREATE TABLE Orders (
    order_id     INT IDENTITY(1,1) PRIMARY KEY,
    customer_id  INT           NOT NULL,
    order_date   DATETIME      NOT NULL DEFAULT GETDATE(),
    status       VARCHAR(20)   NOT NULL DEFAULT 'Pending'
                 CHECK (status IN ('Pending','Paid','Shipped','Delivered','Cancelled')),
    total_amount DECIMAL(12,2) NOT NULL DEFAULT 0,
    CONSTRAINT FK_Orders_Customers FOREIGN KEY (customer_id) REFERENCES Customers(customer_id)
);

-- junction table: many-to-many between Orders and Products
CREATE TABLE OrderItems (
    order_item_id INT IDENTITY(1,1) PRIMARY KEY,
    order_id      INT           NOT NULL,
    product_id    INT           NOT NULL,
    quantity      INT           NOT NULL CHECK (quantity > 0),
    unit_price    DECIMAL(10,2) NOT NULL,
    CONSTRAINT FK_OrderItems_Orders   FOREIGN KEY (order_id)   REFERENCES Orders(order_id),
    CONSTRAINT FK_OrderItems_Products FOREIGN KEY (product_id) REFERENCES Products(product_id),
    CONSTRAINT UQ_OrderItems_order_product UNIQUE (order_id, product_id)
);

CREATE TABLE Reviews (
    review_id   INT IDENTITY(1,1) PRIMARY KEY,
    product_id  INT           NOT NULL,
    customer_id INT           NOT NULL,
    rating      INT           NOT NULL CHECK (rating BETWEEN 1 AND 5),
    comment     NVARCHAR(300),
    created_at  DATETIME      NOT NULL DEFAULT GETDATE(),
    CONSTRAINT FK_Reviews_Products  FOREIGN KEY (product_id)  REFERENCES Products(product_id),
    CONSTRAINT FK_Reviews_Customers FOREIGN KEY (customer_id) REFERENCES Customers(customer_id)
);

-- small stand-alone log table (used for the TRUNCATE demo and by the trigger later)
CREATE TABLE ActivityLog (
    log_id    INT IDENTITY(1,1) PRIMARY KEY,
    action    VARCHAR(200) NOT NULL,
    logged_at DATETIME     NOT NULL DEFAULT GETDATE()
);
GO

-- INDEXES: unique and non-unique
CREATE UNIQUE INDEX UX_Customers_email    ON Customers(email);
CREATE INDEX IX_Products_category         ON Products(category_id);
CREATE INDEX IX_Products_price            ON Products(price);
CREATE INDEX IX_Orders_customer_date      ON Orders(customer_id, order_date);
CREATE INDEX IX_OrderItems_product        ON OrderItems(product_id);
CREATE INDEX IX_Reviews_product           ON Reviews(product_id);
GO

-- ================= PART 2: DATA MANIPULATION =================
-- INSERT (multi-row)
INSERT INTO Categories (name) VALUES
('Laptops'), ('Desktops'), ('Monitors'),
('Components'), ('Peripherals'), ('Networking');

INSERT INTO Brands (name, country) VALUES
('Dell', 'USA'), ('HP', 'USA'), ('Lenovo', 'China'),
('Apple', 'USA'), ('ASUS', 'Taiwan'), ('Logitech', 'Switzerland');

INSERT INTO Products (sku, name, description, price, stock, category_id, brand_id) VALUES
('LP-DELL-XPS13',  'Dell XPS 13',                  '13-inch ultrabook, 16 GB RAM, 512 GB SSD', 1199.00, 15, 1, 1),
('LP-HP-ENVY15',   'HP Envy 15',                   '15.6-inch laptop, Ryzen 7, 16 GB RAM',      949.99, 20, 1, 2),
('LP-LEN-T14',     'Lenovo ThinkPad T14',          '14-inch business laptop',                  1099.00, 12, 1, 3),
('LP-APL-MBA13',   'Apple MacBook Air 13',         'M2 chip, 8 GB RAM, 256 GB SSD',            1249.00, 10, 1, 4),
('DT-DELL-OPT7',   'Dell OptiPlex 7010',           'Small form factor office desktop',          799.00,  8, 2, 1),
('DT-ASUS-ROG',    'ASUS ROG Strix GT15',          'Gaming desktop, RTX 4070, 32 GB RAM',      1799.50,  5, 2, 5),
('MN-DELL-U27',    'Dell UltraSharp 27',           '27-inch 4K monitor',                        489.00, 14, 3, 1),
('MN-ASUS-VG24',   'ASUS VG249Q',                  '24-inch 144 Hz gaming monitor',             199.99, 25, 3, 5),
('CP-ASUS-B650',   'ASUS Prime B650 Motherboard',  'AM5 ATX motherboard',                       179.00, 18, 4, 5),
('CP-HP-SSD1TB',   'HP FX900 1 TB NVMe SSD',       'PCIe 4.0 solid state drive',                 89.90, 40, 4, 2),
('PR-LOG-MXM3',    'Logitech MX Master 3S',        'Wireless performance mouse',                 99.99, 50, 5, 6),
('PR-LOG-K380',    'Logitech K380 Keyboard',       'Compact Bluetooth keyboard',                 39.90, 60, 5, 6),
('PR-LOG-C920',    'Logitech C920 Webcam',         'Full HD webcam',                             69.00, 30, 5, 6),
('NW-ASUS-AX58',   'ASUS RT-AX58U Router',         'Wi-Fi 6 router',                            129.00, 22, 6, 5),
('LP-ASUS-ZEN14',  'ASUS Zenbook 14',              '14-inch OLED laptop (out of stock)',        999.00,  0, 1, 5);

INSERT INTO Customers (first_name, last_name, email, phone, city) VALUES
('Jonas',  'Petrauskas',  'jonas.petrauskas@example.com',  '+37060000001', 'Vilnius'),
('Ieva',   'Kazlauskaite','ieva.kazlauskaite@example.com', '+37060000002', 'Kaunas'),
('Mark',   'Johnson',     'mark.johnson@example.com',      '+37060000003', 'Klaipeda'),
('Sara',   'Ahmed',       'sara.ahmed@example.com',        '+37060000004', 'Vilnius'),
('Liam',   'O''Connor',   'liam.oconnor@example.com',      '+37060000005', 'Siauliai'),
('Emma',   'Schmidt',     'emma.schmidt@example.com',      '+37060000006', 'Kaunas'),
('Tomas',  'Vaitkus',     'tomas.vaitkus@example.com',     '+37060000007', 'Vilnius'),
('Nora',   'Williams',    'nora.williams@example.com',     '+37060000008', 'Panevezys');

INSERT INTO Orders (customer_id, order_date, status) VALUES
(1, '2026-09-03', 'Delivered'),
(2, '2026-09-10', 'Delivered'),
(3, '2026-09-18', 'Shipped'),
(1, '2026-10-02', 'Paid'),
(4, '2026-10-05', 'Delivered'),
(5, '2026-10-12', 'Pending'),
(6, '2026-10-20', 'Cancelled'),
(2, '2026-10-25', 'Paid');

INSERT INTO OrderItems (order_id, product_id, quantity, unit_price) VALUES
(1, 1, 1, 1199.00), (1, 11, 1, 99.99),
(2, 2, 1,  949.99), (2, 12, 1, 39.90), (2, 13, 1, 69.00),
(3, 7, 2,  489.00),
(4, 4, 1, 1249.00), (4, 11, 1, 99.99),
(5, 6, 1, 1799.50),
(6, 8, 2,  199.99), (6, 10, 1, 89.90),
(7, 3, 1, 1099.00),
(8, 14, 1, 129.00), (8, 9, 1, 179.00), (8, 10, 2, 89.90);

INSERT INTO Reviews (product_id, customer_id, rating, comment) VALUES
(1,  1, 5, 'Fast and light'),
(11, 1, 4, 'Great mouse'),
(2,  2, 4, 'Good screen'),
(7,  3, 5, 'Sharp 4K picture'),
(4,  1, 5, 'Excellent battery life'),
(6,  4, 5, 'Runs every game'),
(8,  5, 3, 'Okay for the price'),
(12, 2, 4, 'Compact and quiet');

INSERT INTO ActivityLog (action) VALUES
('test entry 1'), ('test entry 2'), ('test entry 3');
GO

-- UPDATE
-- order totals calculated from their items
UPDATE Orders
SET total_amount = (SELECT SUM(quantity * unit_price)
                    FROM OrderItems
                    WHERE OrderItems.order_id = Orders.order_id);

-- change a few specific fields
UPDATE Orders    SET status = 'Shipped' WHERE order_id = 4;
UPDATE Products  SET stock = stock + 10 WHERE sku = 'PR-LOG-K380';
UPDATE Products  SET price = 179.99     WHERE sku = 'MN-ASUS-VG24';
UPDATE Customers SET city = 'Vilnius', phone = '+37060000099'
WHERE email = 'liam.oconnor@example.com';
GO

-- DELETE with conditions
-- 1) remove cancelled orders (items first, because of the foreign key)
DELETE FROM OrderItems
WHERE order_id IN (SELECT order_id FROM Orders WHERE status = 'Cancelled');
DELETE FROM Orders WHERE status = 'Cancelled';

-- 2) remove products that are out of stock and were never ordered
DELETE FROM Products
WHERE stock = 0
  AND product_id NOT IN (SELECT product_id FROM OrderItems);

-- TRUNCATE: remove ALL rows of a table at once
TRUNCATE TABLE ActivityLog;
GO

-- ================= CHECK =================
SELECT 'Categories'  AS table_name, COUNT(*) AS total FROM Categories
UNION ALL SELECT 'Brands',      COUNT(*) FROM Brands
UNION ALL SELECT 'Products',    COUNT(*) FROM Products
UNION ALL SELECT 'Customers',   COUNT(*) FROM Customers
UNION ALL SELECT 'Orders',      COUNT(*) FROM Orders
UNION ALL SELECT 'OrderItems',  COUNT(*) FROM OrderItems
UNION ALL SELECT 'Reviews',     COUNT(*) FROM Reviews
UNION ALL SELECT 'ActivityLog', COUNT(*) FROM ActivityLog;

SELECT order_id, customer_id, status, total_amount FROM Orders;