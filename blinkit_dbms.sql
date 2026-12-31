-- ====================================================================
-- Blinkit: Dark Store Inventory, Order Fulfilment & Operational Analytics
-- SQLite-Compatible Version (for DB Browser for SQLite)
-- ====================================================================

PRAGMA foreign_keys = ON;

DROP TABLE IF EXISTS deliveries;
DROP TABLE IF EXISTS delivery_partners;
DROP TABLE IF EXISTS order_items;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS replenishment_orders;
DROP TABLE IF EXISTS suppliers;
DROP TABLE IF EXISTS store_inventory;
DROP TABLE IF EXISTS products;
DROP TABLE IF EXISTS categories;
DROP TABLE IF EXISTS customers;
DROP TABLE IF EXISTS dark_stores;
DROP TABLE IF EXISTS delivery_zones;
DROP VIEW IF EXISTS vw_low_stock_alerts;

-- --------------------------------------------------------------------
-- 1. SCHEMA CREATION (12 Normalized Tables in 3NF)
-- --------------------------------------------------------------------
CREATE TABLE delivery_zones (
  zone_id INTEGER PRIMARY KEY AUTOINCREMENT,
  zone_name TEXT NOT NULL UNIQUE,
  city TEXT NOT NULL
);

CREATE TABLE dark_stores (
  store_id INTEGER PRIMARY KEY AUTOINCREMENT,
  zone_id INTEGER NOT NULL,
  store_name TEXT NOT NULL,
  capacity_skus INTEGER NOT NULL CHECK (capacity_skus > 0),
  FOREIGN KEY (zone_id) REFERENCES delivery_zones(zone_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
);

CREATE TABLE customers (
  customer_id INTEGER PRIMARY KEY AUTOINCREMENT,
  full_name TEXT NOT NULL,
  phone TEXT NOT NULL UNIQUE,
  zone_id INTEGER NOT NULL,
  created_at TEXT NOT NULL,
  FOREIGN KEY (zone_id) REFERENCES delivery_zones(zone_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
);

CREATE TABLE categories (
  category_id INTEGER PRIMARY KEY AUTOINCREMENT,
  category_name TEXT NOT NULL UNIQUE
);

CREATE TABLE products (
  product_id INTEGER PRIMARY KEY AUTOINCREMENT,
  category_id INTEGER NOT NULL,
  sku_code TEXT NOT NULL UNIQUE,
  product_name TEXT NOT NULL,
  current_price REAL NOT NULL CHECK (current_price > 0),
  FOREIGN KEY (category_id) REFERENCES categories(category_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
);

CREATE TABLE store_inventory (
  store_id INTEGER NOT NULL,
  product_id INTEGER NOT NULL,
  stock_qty INTEGER NOT NULL CHECK (stock_qty >= 0),
  reorder_level INTEGER NOT NULL DEFAULT 15 CHECK (reorder_level >= 0),
  PRIMARY KEY (store_id, product_id),
  FOREIGN KEY (store_id) REFERENCES dark_stores(store_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  FOREIGN KEY (product_id) REFERENCES products(product_id)
    ON UPDATE CASCADE ON DELETE CASCADE
);

CREATE TABLE suppliers (
  supplier_id INTEGER PRIMARY KEY AUTOINCREMENT,
  supplier_name TEXT NOT NULL,
  contact_email TEXT UNIQUE
);

CREATE TABLE replenishment_orders (
  replen_id INTEGER PRIMARY KEY AUTOINCREMENT,
  store_id INTEGER NOT NULL,
  supplier_id INTEGER NOT NULL,
  product_id INTEGER NOT NULL,
  qty_received INTEGER NOT NULL CHECK (qty_received > 0),
  received_date TEXT NOT NULL,
  FOREIGN KEY (store_id) REFERENCES dark_stores(store_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  FOREIGN KEY (supplier_id) REFERENCES suppliers(supplier_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  FOREIGN KEY (product_id) REFERENCES products(product_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
);

CREATE TABLE orders (
  order_id INTEGER PRIMARY KEY AUTOINCREMENT,
  customer_id INTEGER NOT NULL,
  store_id INTEGER NOT NULL,
  order_ts TEXT NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('Placed','Packing','Out for Delivery','Delivered','Cancelled')),
  total_amount REAL NOT NULL CHECK (total_amount >= 0),
  FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  FOREIGN KEY (store_id) REFERENCES dark_stores(store_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
);

CREATE TABLE order_items (
  order_id INTEGER NOT NULL,
  product_id INTEGER NOT NULL,
  qty INTEGER NOT NULL CHECK (qty > 0),
  unit_price_at_order REAL NOT NULL CHECK (unit_price_at_order > 0),
  PRIMARY KEY (order_id, product_id),
  FOREIGN KEY (order_id) REFERENCES orders(order_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  FOREIGN KEY (product_id) REFERENCES products(product_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
);

CREATE TABLE delivery_partners (
  partner_id INTEGER PRIMARY KEY AUTOINCREMENT,
  partner_name TEXT NOT NULL,
  vehicle_type TEXT NOT NULL CHECK (vehicle_type IN ('EV Bike','Petrol Bike','Cycle')),
  is_active INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE deliveries (
  delivery_id INTEGER PRIMARY KEY AUTOINCREMENT,
  order_id INTEGER NOT NULL UNIQUE,
  partner_id INTEGER NOT NULL,
  dispatched_at TEXT NOT NULL,
  picked_up_at TEXT NOT NULL,
  delivered_at TEXT,
  rider_rating INTEGER CHECK (rider_rating IS NULL OR (rider_rating BETWEEN 1 AND 5)),
  CHECK (picked_up_at >= dispatched_at),
  CHECK (delivered_at IS NULL OR delivered_at >= picked_up_at),
  FOREIGN KEY (order_id) REFERENCES orders(order_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  FOREIGN KEY (partner_id) REFERENCES delivery_partners(partner_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
);

-- --------------------------------------------------------------------
-- 2. SEED DATA (Master Records + 60 Orders + Edge Cases)
-- --------------------------------------------------------------------
INSERT INTO delivery_zones (zone_name, city) VALUES
('Indiranagar', 'Bengaluru'),
('Koramangala', 'Bengaluru'),
('Saket', 'Delhi'),
('Andheri West', 'Mumbai');

INSERT INTO dark_stores (zone_id, store_name, capacity_skus) VALUES
(1, 'Blinkit DS-Indiranagar', 3200),
(2, 'Blinkit DS-Koramangala', 3800),
(3, 'Blinkit DS-Saket', 4000),
(4, 'Blinkit DS-Andheri', 3500);

INSERT INTO categories (category_name) VALUES
('Dairy & Eggs'),
('Fruits & Veg'),
('Snacks & Beverages'),
('Personal Care'),
('Household');

INSERT INTO products (category_id, sku_code, product_name, current_price) VALUES
(1, 'SKU-MLK-1L', 'Full Cream Milk 1L', 68.00),
(1, 'SKU-EGG-12', 'Farm Fresh Eggs (12 pcs)', 95.00),
(1, 'SKU-CRD-400', 'Fresh Curd 400g', 42.00),
(2, 'SKU-BNN-6', 'Robusta Bananas (6 pcs)', 45.00),
(2, 'SKU-TOM-500', 'Hybrid Tomatoes 500g', 32.00),
(2, 'SKU-ONN-1K', 'Nashik Onions 1kg', 48.00),
(3, 'SKU-CHP-90', 'Salted Potato Chips 90g', 30.00),
(3, 'SKU-COL-750', 'Cola Soft Drink 750ml', 45.00),
(3, 'SKU-COF-100', 'Instant Coffee 100g', 240.00),
(4, 'SKU-SHP-180', 'Herbal Shampoo 180ml', 185.00),
(4, 'SKU-SOP-3', 'Bath Soap Pack (3 pcs)', 120.00),
(5, 'SKU-DET-1K', 'Liquid Detergent 1L', 265.00);

INSERT INTO store_inventory (store_id, product_id, stock_qty, reorder_level) VALUES
(1, 1, 5, 20), (1, 2, 28, 20), (1, 3, 60, 20), (1, 4, 9, 20),
(1, 5, 53, 20), (1, 6, 42, 20), (1, 7, 30, 12), (1, 8, 86, 12),
(1, 9, 28, 12), (1, 10, 71, 12), (1, 11, 21, 12), (1, 12, 20, 12),
(2, 1, 4, 20), (2, 2, 52, 20), (2, 3, 54, 20), (2, 4, 89, 20),
(2, 5, 2, 20), (2, 6, 50, 20), (2, 7, 86, 12), (2, 8, 70, 12),
(2, 9, 45, 12), (2, 10, 74, 12), (2, 11, 52, 12), (2, 12, 17, 12),
(3, 1, 45, 20), (3, 2, 79, 20), (3, 3, 68, 20), (3, 4, 60, 20),
(3, 5, 44, 20), (3, 6, 52, 20), (3, 7, 60, 12), (3, 8, 3, 12),
(3, 9, 28, 12), (3, 10, 65, 12), (3, 11, 29, 12), (3, 12, 62, 12),
(4, 1, 69, 20), (4, 2, 58, 20), (4, 3, 30, 20), (4, 4, 83, 20),
(4, 5, 40, 20), (4, 6, 73, 20), (4, 7, 27, 12), (4, 8, 87, 12),
(4, 9, 54, 12), (4, 10, 63, 12), (4, 11, 90, 12), (4, 12, 41, 12);

INSERT INTO suppliers (supplier_name, contact_email) VALUES
('Amul Dairy Distributors', 'orders@amuldist.example'),
('FreshFarms AgriCo', 'supply@freshfarms.example'),
('Metro FMCG Wholesale', 'bulk@metrofmcg.example'),
('CleanCare Essentials', 'vendor@cleancare.example');

INSERT INTO replenishment_orders (store_id, supplier_id, product_id, qty_received, received_date) VALUES
(1, 2, 1, 114, '2026-01-25'), (2, 4, 2, 111, '2026-03-14'), (3, 3, 3, 130, '2026-02-10'),
(3, 1, 12, 83, '2026-03-24'), (2, 4, 3, 137, '2026-02-18'), (2, 3, 11, 54, '2026-02-13'),
(1, 4, 6, 108, '2026-01-23'), (2, 3, 10, 94, '2026-04-08'), (4, 4, 7, 76, '2026-02-17'),
(2, 3, 4, 149, '2026-03-30'), (4, 2, 6, 75, '2026-03-21'), (4, 1, 2, 68, '2026-02-03'),
(2, 4, 11, 56, '2026-03-05'), (4, 4, 10, 175, '2026-02-16'), (1, 1, 11, 177, '2026-02-18'),
(3, 3, 2, 151, '2026-02-04'), (4, 3, 1, 168, '2026-02-06'), (1, 3, 11, 169, '2026-04-02'),
(2, 3, 3, 81, '2026-03-25'), (1, 3, 10, 165, '2026-01-17'), (1, 3, 6, 101, '2026-01-22'),
(2, 1, 10, 61, '2026-03-18'), (1, 2, 9, 72, '2026-04-09'), (4, 2, 9, 107, '2026-03-23'),
(4, 2, 4, 119, '2026-03-07'), (3, 4, 8, 70, '2026-02-15'), (2, 3, 2, 45, '2026-03-31'),
(2, 2, 10, 41, '2026-01-24'), (1, 1, 4, 48, '2026-02-26'), (1, 2, 9, 111, '2026-04-10');

-- Customers 19 & 20 deliberately have ZERO orders (anti-join edge case)
INSERT INTO customers (full_name, phone, zone_id, created_at) VALUES
('Aarav Sharma', '9876543200', 1, '2026-01-01'), ('Diya Nair', '9876543201', 2, '2026-02-02'),
('Kabir Mehta', '9876543202', 3, '2026-03-03'), ('Ananya Verma', '9876543203', 4, '2026-01-04'),
('Rohan Iyer', '9876543204', 1, '2026-02-05'), ('Sneha Kulkarni', '9876543205', 2, '2026-03-06'),
('Vikram Singh', '9876543206', 3, '2026-01-07'), ('Priya Patel', '9876543207', 4, '2026-02-08'),
('Arjun Reddy', '9876543208', 1, '2026-03-09'), ('Meera Joshi', '9876543209', 2, '2026-01-10'),
('Siddharth Rao', '9876543210', 3, '2026-02-11'), ('Neha Kapoor', '9876543211', 4, '2026-03-12'),
('Karan Malhotra', '9876543212', 1, '2026-01-13'), ('Ishita Das', '9876543213', 2, '2026-02-14'),
('Devansh Jain', '9876543214', 3, '2026-03-15'), ('Ritika Bose', '9876543215', 4, '2026-01-16'),
('Aditya Chauhan', '9876543216', 1, '2026-02-17'), ('Tanvi Deshmukh', '9876543217', 2, '2026-03-18'),
('Nikhil Gupta', '9876543218', 3, '2026-01-19'), ('Pooja Menon', '9876543219', 4, '2026-02-20');

INSERT INTO delivery_partners (partner_name, vehicle_type, is_active) VALUES
('Rajesh Kumar', 'EV Bike', 1), ('Suresh Yadav', 'Petrol Bike', 1),
('Imran Khan', 'EV Bike', 1), ('Mahesh Verma', 'Cycle', 1),
('Deepak Tiwari', 'EV Bike', 1), ('Santosh Naik', 'Petrol Bike', 1),
('Ajay Sharma', 'EV Bike', 0), ('Ramesh Pillai', 'Petrol Bike', 1);

INSERT INTO orders (order_id, customer_id, store_id, order_ts, status, total_amount) VALUES
(1, 13, 3, '2026-03-19 12:52:00', 'Delivered', 702.00), (2, 16, 2, '2026-01-27 16:40:00', 'Delivered', 42.00),
(3, 8, 1, '2026-04-09 09:23:00', 'Delivered', 1289.00), (4, 10, 4, '2026-03-01 09:14:00', 'Delivered', 135.00),
(5, 9, 2, '2026-03-05 09:10:00', 'Delivered', 112.00), (6, 18, 3, '2026-04-14 09:46:00', 'Delivered', 317.00),
(7, 11, 2, '2026-04-17 18:49:00', 'Delivered', 381.00), (8, 5, 3, '2026-02-09 15:32:00', 'Delivered', 1193.00),
(9, 5, 1, '2026-02-28 14:13:00', 'Delivered', 48.00), (10, 14, 2, '2026-02-19 10:46:00', 'Cancelled', 234.00),
(11, 11, 4, '2026-04-15 12:14:00', 'Cancelled', 262.00), (12, 7, 4, '2026-03-05 13:12:00', 'Delivered', 203.00),
(13, 12, 4, '2026-04-16 17:09:00', 'Delivered', 417.00), (14, 11, 4, '2026-04-07 16:43:00', 'Packing', 90.00),
(15, 14, 1, '2026-03-27 17:11:00', 'Delivered', 138.00), (16, 10, 3, '2026-04-15 14:58:00', 'Packing', 542.00),
(17, 6, 3, '2026-03-12 17:21:00', 'Delivered', 64.00), (18, 15, 4, '2026-04-16 11:38:00', 'Delivered', 329.00),
(19, 8, 4, '2026-04-08 09:14:00', 'Cancelled', 595.00), (20, 1, 1, '2026-03-15 11:44:00', 'Delivered', 375.00),
(21, 17, 3, '2026-03-17 18:27:00', 'Delivered', 1167.00), (22, 15, 1, '2026-04-21 12:52:00', 'Delivered', 208.00),
(23, 5, 2, '2026-01-28 15:04:00', 'Delivered', 438.00), (24, 12, 3, '2026-03-10 15:09:00', 'Delivered', 180.00),
(25, 13, 2, '2026-03-20 10:10:00', 'Out for Delivery', 90.00), (26, 14, 2, '2026-03-20 11:06:00', 'Delivered', 64.00),
(27, 13, 3, '2026-03-14 12:18:00', 'Packing', 45.00), (28, 3, 1, '2026-01-23 12:13:00', 'Delivered', 253.00),
(29, 7, 4, '2026-04-19 12:22:00', 'Delivered', 507.00), (30, 7, 1, '2026-04-05 19:47:00', 'Delivered', 381.00),
(31, 14, 3, '2026-01-28 16:38:00', 'Delivered', 218.00), (32, 17, 3, '2026-04-08 17:11:00', 'Cancelled', 235.00),
(33, 8, 4, '2026-04-02 18:24:00', 'Cancelled', 469.00), (34, 9, 3, '2026-02-24 18:10:00', 'Delivered', 428.00),
(35, 16, 4, '2026-03-18 08:17:00', 'Delivered', 32.00), (36, 12, 4, '2026-03-31 17:03:00', 'Delivered', 876.00),
(37, 7, 3, '2026-02-04 17:08:00', 'Delivered', 375.00), (38, 10, 1, '2026-02-13 13:03:00', 'Cancelled', 138.00),
(39, 18, 2, '2026-02-24 08:46:00', 'Delivered', 480.00), (40, 10, 4, '2026-03-22 15:31:00', 'Delivered', 184.00),
(41, 5, 3, '2026-01-30 12:14:00', 'Cancelled', 480.00), (42, 8, 4, '2026-03-18 15:33:00', 'Delivered', 677.00),
(43, 3, 2, '2026-02-19 10:57:00', 'Delivered', 42.00), (44, 2, 2, '2026-02-25 12:49:00', 'Delivered', 516.00),
(45, 6, 3, '2026-04-06 17:42:00', 'Delivered', 685.00), (46, 15, 1, '2026-04-06 08:40:00', 'Out for Delivery', 533.00),
(47, 2, 2, '2026-03-21 16:51:00', 'Delivered', 266.00), (48, 11, 4, '2026-04-18 16:27:00', 'Delivered', 420.00),
(49, 17, 1, '2026-04-14 17:15:00', 'Delivered', 457.00), (50, 10, 4, '2026-04-19 16:16:00', 'Cancelled', 204.00),
(51, 8, 2, '2026-02-28 17:24:00', 'Cancelled', 480.00), (52, 3, 2, '2026-02-03 15:52:00', 'Delivered', 120.00),
(53, 9, 4, '2026-03-22 16:03:00', 'Delivered', 525.00), (54, 9, 4, '2026-03-04 16:39:00', 'Out for Delivery', 855.00),
(55, 18, 4, '2026-03-05 13:40:00', 'Delivered', 756.00), (56, 13, 4, '2026-04-14 19:07:00', 'Cancelled', 249.00),
(57, 11, 1, '2026-03-17 09:42:00', 'Delivered', 582.00), (58, 18, 4, '2026-03-01 18:41:00', 'Delivered', 1159.00),
(59, 6, 3, '2026-01-23 08:47:00', 'Delivered', 248.00), (60, 6, 1, '2026-04-08 14:31:00', 'Delivered', 230.00);

INSERT INTO order_items (order_id, product_id, qty, unit_price_at_order) VALUES
(1, 9, 2, 240.00), (1, 8, 1, 45.00), (1, 3, 1, 42.00), (1, 4, 3, 45.00),
(2, 3, 1, 42.00), (3, 11, 2, 120.00), (3, 10, 1, 185.00), (3, 9, 3, 240.00),
(3, 6, 3, 48.00), (4, 8, 3, 45.00), (5, 6, 1, 48.00), (5, 5, 2, 32.00),
(6, 5, 1, 32.00), (6, 2, 3, 95.00), (7, 9, 1, 240.00), (7, 8, 1, 45.00),
(7, 5, 3, 32.00), (8, 9, 3, 240.00), (8, 1, 1, 68.00), (8, 2, 3, 95.00),
(8, 11, 1, 120.00), (9, 6, 1, 48.00), (10, 7, 1, 30.00), (10, 1, 3, 68.00),
(11, 3, 1, 42.00), (11, 2, 2, 95.00), (11, 7, 1, 30.00), (12, 4, 3, 45.00),
(12, 1, 1, 68.00), (13, 1, 1, 68.00), (13, 2, 3, 95.00), (13, 5, 2, 32.00),
(14, 7, 3, 30.00), (15, 6, 1, 48.00), (15, 7, 3, 30.00), (16, 7, 1, 30.00),
(16, 5, 1, 32.00), (16, 9, 2, 240.00), (17, 5, 2, 32.00), (18, 3, 1, 42.00),
(18, 2, 1, 95.00), (18, 5, 3, 32.00), (18, 6, 2, 48.00), (19, 7, 2, 30.00),
(19, 10, 2, 185.00), (19, 4, 1, 45.00), (19, 11, 1, 120.00), (20, 9, 1, 240.00),
(20, 8, 3, 45.00), (21, 9, 2, 240.00), (21, 8, 2, 45.00), (21, 3, 1, 42.00),
(21, 10, 3, 185.00), (22, 5, 2, 32.00), (22, 6, 3, 48.00), (23, 6, 1, 48.00),
(23, 9, 1, 240.00), (23, 8, 2, 45.00), (23, 7, 2, 30.00), (24, 8, 2, 45.00),
(24, 4, 2, 45.00), (25, 7, 3, 30.00), (26, 5, 2, 32.00), (27, 8, 1, 45.00),
(28, 1, 1, 68.00), (28, 10, 1, 185.00), (29, 3, 1, 42.00), (29, 10, 2, 185.00),
(29, 2, 1, 95.00), (30, 2, 3, 95.00), (30, 5, 3, 32.00), (31, 1, 1, 68.00),
(31, 7, 2, 30.00), (31, 8, 2, 45.00), (32, 8, 1, 45.00), (32, 7, 1, 30.00),
(32, 5, 2, 32.00), (32, 6, 2, 48.00), (33, 6, 1, 48.00), (33, 1, 2, 68.00),
(33, 8, 1, 45.00), (33, 11, 2, 120.00), (34, 9, 1, 240.00), (34, 1, 1, 68.00),
(34, 11, 1, 120.00), (35, 5, 1, 32.00), (36, 7, 2, 30.00), (36, 9, 3, 240.00),
(36, 6, 2, 48.00), (37, 4, 3, 45.00), (37, 11, 2, 120.00), (38, 6, 2, 48.00),
(38, 3, 1, 42.00), (39, 9, 2, 240.00), (40, 3, 2, 42.00), (40, 1, 1, 68.00),
(40, 5, 1, 32.00), (41, 9, 2, 240.00), (42, 10, 3, 185.00), (42, 7, 3, 30.00),
(42, 5, 1, 32.00), (43, 3, 1, 42.00), (44, 2, 2, 95.00), (44, 4, 1, 45.00),
(44, 5, 3, 32.00), (44, 10, 1, 185.00), (45, 8, 3, 45.00), (45, 2, 2, 95.00),
(45, 11, 3, 120.00), (46, 6, 1, 48.00), (46, 10, 1, 185.00), (46, 5, 3, 32.00),
(46, 1, 3, 68.00), (47, 5, 1, 32.00), (47, 3, 2, 42.00), (47, 7, 2, 30.00),
(47, 8, 2, 45.00), (48, 11, 1, 120.00), (48, 7, 2, 30.00), (48, 9, 1, 240.00),
(49, 7, 3, 30.00), (49, 1, 2, 68.00), (49, 4, 3, 45.00), (49, 6, 2, 48.00),
(50, 1, 3, 68.00), (51, 9, 2, 240.00), (52, 11, 1, 120.00), (53, 8, 1, 45.00),
(53, 9, 2, 240.00), (54, 1, 3, 68.00), (54, 5, 3, 32.00), (54, 10, 3, 185.00),
(55, 8, 3, 45.00), (55, 6, 2, 48.00), (55, 4, 1, 45.00), (55, 9, 2, 240.00),
(56, 8, 1, 45.00), (56, 1, 3, 68.00), (57, 1, 1, 68.00), (57, 3, 2, 42.00),
(57, 7, 2, 30.00), (57, 10, 2, 185.00), (58, 9, 3, 240.00), (58, 1, 3, 68.00),
(58, 2, 2, 95.00), (58, 4, 1, 45.00), (59, 1, 2, 68.00), (59, 5, 2, 32.00),
(59, 6, 1, 48.00), (60, 8, 1, 45.00), (60, 10, 1, 185.00);

INSERT INTO deliveries (order_id, partner_id, dispatched_at, picked_up_at, delivered_at, rider_rating) VALUES
(1, 1, '2026-03-19 12:55:00', '2026-03-19 12:58:00', '2026-03-19 13:01:00', 3),
(2, 2, '2026-01-27 16:43:00', '2026-01-27 16:45:00', '2026-01-27 16:54:00', 3),
(3, 6, '2026-04-09 09:24:00', '2026-04-09 09:27:00', '2026-04-09 09:36:00', 4),
(4, 2, '2026-03-01 09:15:00', '2026-03-01 09:20:00', '2026-03-01 09:26:00', 5),
(5, 5, '2026-03-05 09:13:00', '2026-03-05 09:19:00', '2026-03-05 09:30:00', 3),
(6, 3, '2026-04-14 09:48:00', '2026-04-14 09:51:00', '2026-04-14 09:57:00', 5),
(7, 7, '2026-04-17 18:51:00', '2026-04-17 18:52:00', '2026-04-17 18:55:00', 4),
(8, 6, '2026-02-09 15:35:00', '2026-02-09 15:40:00', '2026-02-09 15:45:00', 5),
(9, 4, '2026-02-28 14:16:00', '2026-02-28 14:17:00', '2026-02-28 14:25:00', 5),
(12, 7, '2026-03-05 13:14:00', '2026-03-05 13:17:00', '2026-03-05 13:21:00', 4),
(13, 1, '2026-04-16 17:10:00', '2026-04-16 17:15:00', '2026-04-16 17:24:00', 4),
(14, 4, '2026-04-07 16:45:00', '2026-04-07 16:46:00', NULL, NULL),
(15, 6, '2026-03-27 17:14:00', '2026-03-27 17:17:00', '2026-03-27 17:21:00', 5),
(16, 7, '2026-04-15 15:01:00', '2026-04-15 15:07:00', NULL, NULL),
(17, 4, '2026-03-12 17:23:00', '2026-03-12 17:28:00', '2026-03-12 17:36:00', 5),
(18, 4, '2026-04-16 11:39:00', '2026-04-16 11:41:00', '2026-04-16 11:44:00', 3),
(20, 4, '2026-03-15 11:45:00', '2026-03-15 11:49:00', '2026-03-15 11:54:00', 5),
(21, 5, '2026-03-17 18:30:00', '2026-03-17 18:34:00', '2026-03-17 18:40:00', 4),
(22, 2, '2026-04-21 12:53:00', '2026-04-21 12:55:00', '2026-04-21 13:01:00', 5),
(23, 1, '2026-01-28 15:07:00', '2026-01-28 15:11:00', '2026-01-28 15:21:00', 3),
(24, 8, '2026-03-10 15:10:00', '2026-03-10 15:14:00', '2026-03-10 15:22:00', 5),
(25, 1, '2026-03-20 10:11:00', '2026-03-20 10:17:00', NULL, NULL),
(26, 6, '2026-03-20 11:07:00', '2026-03-20 11:11:00', '2026-03-20 11:19:00', 4),
(27, 1, '2026-03-14 12:20:00', '2026-03-14 12:22:00', NULL, NULL),
(28, 3, '2026-01-23 12:15:00', '2026-01-23 12:21:00', '2026-01-23 12:25:00', 5),
(29, 1, '2026-04-19 12:24:00', '2026-04-19 12:29:00', '2026-04-19 12:38:00', 5),
(30, 2, '2026-04-05 19:50:00', '2026-04-05 19:51:00', '2026-04-05 19:59:00', 5),
(31, 8, '2026-01-28 16:41:00', '2026-01-28 16:43:00', '2026-01-28 16:52:00', 4),
(34, 7, '2026-02-24 18:12:00', '2026-02-24 18:17:00', '2026-02-24 18:23:00', 5),
(35, 7, '2026-03-18 08:20:00', '2026-03-18 08:22:00', '2026-03-18 08:29:00', 5),
(36, 5, '2026-03-31 17:05:00', '2026-03-31 17:08:00', '2026-03-31 17:14:00', 3),
(37, 5, '2026-02-04 17:11:00', '2026-02-04 17:16:00', '2026-02-04 17:27:00', 5),
(39, 3, '2026-02-24 08:49:00', '2026-02-24 08:53:00', '2026-02-24 08:57:00', 3),
(40, 7, '2026-03-22 15:33:00', '2026-03-22 15:34:00', '2026-03-22 15:37:00', 4),
(42, 2, '2026-03-18 15:34:00', '2026-03-18 15:40:00', '2026-03-18 15:46:00', 4),
(43, 7, '2026-02-19 10:59:00', '2026-02-19 11:05:00', '2026-02-19 11:15:00', 4),
(44, 3, '2026-02-25 12:51:00', '2026-02-25 12:53:00', '2026-02-25 12:57:00', 3),
(45, 7, '2026-04-06 17:44:00', '2026-04-06 17:49:00', '2026-04-06 18:00:00', 5),
(46, 1, '2026-04-06 08:43:00', '2026-04-06 08:46:00', NULL, NULL),
(47, 6, '2026-03-21 16:53:00', '2026-03-21 16:59:00', '2026-03-21 17:03:00', 4),
(48, 6, '2026-04-18 16:29:00', '2026-04-18 16:32:00', '2026-04-18 16:36:00', 5),
(49, 1, '2026-04-14 17:16:00', '2026-04-14 17:19:00', '2026-04-14 17:30:00', 4),
(52, 8, '2026-02-03 15:55:00', '2026-02-03 15:58:00', '2026-02-03 16:09:00', 5),
(53, 4, '2026-03-22 16:06:00', '2026-03-22 16:11:00', '2026-03-22 16:16:00', 3),
(54, 8, '2026-03-04 16:40:00', '2026-03-04 16:44:00', NULL, NULL),
(55, 1, '2026-03-05 13:42:00', '2026-03-05 13:48:00', '2026-03-05 13:58:00', 5),
(57, 7, '2026-03-17 09:45:00', '2026-03-17 09:46:00', '2026-03-17 09:54:00', 5),
(58, 2, '2026-03-01 18:43:00', '2026-03-01 18:44:00', '2026-03-01 18:48:00', 5),
(59, 4, '2026-01-23 08:50:00', '2026-01-23 08:54:00', '2026-01-23 08:59:00', 4),
(60, 8, '2026-04-08 14:34:00', '2026-04-08 14:37:00', '2026-04-08 14:47:00', 4);

-- --------------------------------------------------------------------
-- 3. VIEW & TRIGGER (SQLite-Native)
-- Note: SQLite does not support Stored Procedures.
-- --------------------------------------------------------------------
CREATE VIEW vw_low_stock_alerts AS
SELECT ds.store_id, ds.store_name, p.sku_code, p.product_name,
       si.stock_qty, si.reorder_level,
       (si.reorder_level - si.stock_qty) AS units_below_threshold
FROM store_inventory si
JOIN dark_stores ds ON si.store_id = ds.store_id
JOIN products p ON si.product_id = p.product_id
WHERE si.stock_qty <= si.reorder_level;

CREATE TRIGGER trg_deduct_inventory_after_order_item
AFTER INSERT ON order_items
FOR EACH ROW
BEGIN
  UPDATE store_inventory
  SET stock_qty = MAX(0, stock_qty - NEW.qty)
  WHERE store_id = (SELECT store_id FROM orders WHERE order_id = NEW.order_id)
    AND product_id = NEW.product_id;
END;

-- --------------------------------------------------------------------
-- 4. 12 MANAGERIAL ANALYTICAL QUERIES (SQLite-Native)
-- Run these individually in the Execute SQL tab!
-- --------------------------------------------------------------------

-- Q1: Low-Stock Alert per Dark Store
SELECT ds.store_name, p.product_name, si.stock_qty, si.reorder_level
FROM store_inventory si
INNER JOIN dark_stores ds ON si.store_id = ds.store_id
INNER JOIN products p ON si.product_id = p.product_id
WHERE si.stock_qty <= si.reorder_level
ORDER BY si.stock_qty ASC;

-- Q2: Inactive Customers with Zero Orders (Anti-Join)
SELECT c.customer_id, c.full_name, c.zone_id, c.created_at
FROM customers c
LEFT JOIN orders o ON c.customer_id = o.customer_id
WHERE o.order_id IS NULL;

-- Q3: Store Revenue & Cancellation Rate
SELECT ds.store_name,
       COUNT(o.order_id) AS total_orders,
       ROUND(SUM(CASE WHEN o.status = 'Delivered' THEN o.total_amount ELSE 0 END), 2) AS net_revenue,
       ROUND(100.0 * SUM(CASE WHEN o.status = 'Cancelled' THEN 1 ELSE 0 END) / COUNT(*), 2) AS cancel_pct
FROM dark_stores ds
JOIN orders o ON ds.store_id = o.store_id
GROUP BY ds.store_id, ds.store_name
ORDER BY net_revenue DESC;

-- Q4: 10-Minute SLA Breach Attribution (using julianday)
SELECT d.delivery_id, ds.store_name,
       ROUND((julianday(d.picked_up_at) - julianday(d.dispatched_at)) * 1440, 1) AS pickup_wait_mins,
       ROUND((julianday(d.delivered_at) - julianday(d.picked_up_at)) * 1440, 1) AS transit_mins,
       ROUND((julianday(d.delivered_at) - julianday(d.dispatched_at)) * 1440, 1) AS total_mins
FROM deliveries d
JOIN orders o ON d.order_id = o.order_id
JOIN dark_stores ds ON o.store_id = ds.store_id
WHERE d.delivered_at IS NOT NULL
  AND (julianday(d.delivered_at) - julianday(d.dispatched_at)) * 1440 > 10
ORDER BY total_mins DESC;

-- Q5: Top-Performing Delivery Partners
SELECT dp.partner_name, dp.vehicle_type,
       COUNT(d.delivery_id) AS trips,
       ROUND(AVG(d.rider_rating), 2) AS avg_rating
FROM delivery_partners dp
JOIN deliveries d ON dp.partner_id = d.partner_id
WHERE d.delivered_at IS NOT NULL
GROUP BY dp.partner_id, dp.partner_name, dp.vehicle_type
HAVING COUNT(d.delivery_id) >= 1
ORDER BY avg_rating DESC, trips DESC;

-- Q6: Unified Stakeholder Contact Directory (UNION)
SELECT full_name AS name, 'Customer' AS role FROM customers
UNION
SELECT supplier_name AS name, 'Supplier' AS role FROM suppliers
ORDER BY role, name;

-- Q7: Category Revenue Contribution
SELECT c.category_name,
       SUM(oi.qty) AS units_sold,
       ROUND(SUM(oi.qty * oi.unit_price_at_order), 2) AS category_revenue
FROM order_items oi
JOIN products p ON oi.product_id = p.product_id
JOIN categories c ON p.category_id = c.category_id
JOIN orders o ON oi.order_id = o.order_id
WHERE o.status = 'Delivered'
GROUP BY c.category_id, c.category_name
ORDER BY category_revenue DESC;

-- Q8: Dead-Stock Candidates (Never Ordered)
SELECT product_id, sku_code, product_name, current_price
FROM products
WHERE product_id NOT IN (SELECT DISTINCT product_id FROM order_items);

-- Q9: Monthly Order Volume Trend (using strftime)
SELECT strftime('%Y-%m', order_ts) AS order_month,
       COUNT(*) AS total_orders,
       ROUND(SUM(total_amount), 2) AS gross_value
FROM orders
GROUP BY order_month
ORDER BY order_month;

-- Q10: Supplier Replenishment Volume per Dark Store
SELECT s.supplier_name, ds.store_name, SUM(r.qty_received) AS total_units
FROM replenishment_orders r
JOIN suppliers s ON r.supplier_id = s.supplier_id
JOIN dark_stores ds ON r.store_id = ds.store_id
GROUP BY s.supplier_id, s.supplier_name, ds.store_id, ds.store_name
ORDER BY total_units DESC;

-- Q11: Customers in the Same Delivery Zone (Self-Join)
SELECT c1.full_name AS customer_a, c2.full_name AS customer_b, dz.zone_name
FROM customers c1
JOIN customers c2 ON c1.zone_id = c2.zone_id AND c1.customer_id < c2.customer_id
JOIN delivery_zones dz ON c1.zone_id = dz.zone_id
ORDER BY dz.zone_name, c1.full_name;

-- Q12: Live Query Against Low-Stock View
SELECT * FROM vw_low_stock_alerts;
