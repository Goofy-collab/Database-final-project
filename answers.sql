-- Create the database
CREATE DATABASE inventory_tracking_system;

USE inventory_tracking_system;


-- TABLE CREATION WITH PROPER CONSTRAINTS AND RELATIONSHIPS

-- 1. SUPPLIERS TABLE (Independent entity)
CREATE TABLE suppliers (
    supplier_id INT PRIMARY KEY AUTO_INCREMENT,
    supplier_name VARCHAR(100) NOT NULL UNIQUE,
    contact_person VARCHAR(80) NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    phone VARCHAR(20) NOT NULL,
    address TEXT NOT NULL,
    city VARCHAR(50) NOT NULL,
    country VARCHAR(50) NOT NULL DEFAULT 'USA',
    postal_code VARCHAR(20),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

-- 2. CATEGORIES TABLE (Independent entity)
CREATE TABLE categories (
    category_id INT PRIMARY KEY AUTO_INCREMENT,
    category_name VARCHAR(80) NOT NULL UNIQUE,
    description TEXT,
    parent_category_id INT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    -- Self-referencing foreign key for subcategories
    FOREIGN KEY (parent_category_id) REFERENCES categories(category_id) 
        ON DELETE SET NULL ON UPDATE CASCADE
);

-- 3. WAREHOUSES TABLE (Independent entity)
CREATE TABLE warehouses (
    warehouse_id INT PRIMARY KEY AUTO_INCREMENT,
    warehouse_name VARCHAR(100) NOT NULL UNIQUE,
    location VARCHAR(200) NOT NULL,
    manager_name VARCHAR(80) NOT NULL,
    capacity INT NOT NULL CHECK (capacity > 0),
    current_stock_count INT NOT NULL DEFAULT 0 CHECK (current_stock_count >= 0),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 4. PRODUCTS TABLE (Depends on suppliers and categories)
CREATE TABLE products (
    product_id INT PRIMARY KEY AUTO_INCREMENT,
    product_name VARCHAR(120) NOT NULL,
    product_code VARCHAR(50) NOT NULL UNIQUE,
    description TEXT,
    category_id INT NOT NULL,
    supplier_id INT NOT NULL,
    unit_price DECIMAL(10,2) NOT NULL CHECK (unit_price >= 0),
    cost_price DECIMAL(10,2) NOT NULL CHECK (cost_price >= 0),
    min_stock_level INT NOT NULL DEFAULT 10 CHECK (min_stock_level >= 0),
    max_stock_level INT NOT NULL DEFAULT 1000 CHECK (max_stock_level >= 0),
    reorder_level INT NOT NULL DEFAULT 20 CHECK (reorder_level >= 0),
    unit_of_measure VARCHAR(20) NOT NULL DEFAULT 'pieces',
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    
    -- Foreign key constraints
    FOREIGN KEY (category_id) REFERENCES categories(category_id) 
        ON DELETE RESTRICT ON UPDATE CASCADE,
    FOREIGN KEY (supplier_id) REFERENCES suppliers(supplier_id) 
        ON DELETE RESTRICT ON UPDATE CASCADE,
        
    -- Multi-column check constraints (table level)
    CONSTRAINT chk_max_greater_than_min CHECK (max_stock_level > min_stock_level),
    CONSTRAINT chk_reorder_valid CHECK (reorder_level >= min_stock_level),
        
    -- Ensure unique product name per category
    UNIQUE KEY unique_product_per_category (product_name, category_id)
);

-- 5. INVENTORY TABLE (Many-to-Many bridge between products and warehouses)
CREATE TABLE inventory (
    inventory_id INT PRIMARY KEY AUTO_INCREMENT,
    product_id INT NOT NULL,
    warehouse_id INT NOT NULL,
    quantity_on_hand INT NOT NULL DEFAULT 0 CHECK (quantity_on_hand >= 0),
    quantity_reserved INT NOT NULL DEFAULT 0 CHECK (quantity_reserved >= 0),
    quantity_available INT GENERATED ALWAYS AS (quantity_on_hand - quantity_reserved) STORED,
    last_updated TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    
    -- Foreign key constraints
    FOREIGN KEY (product_id) REFERENCES products(product_id) 
        ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY (warehouse_id) REFERENCES warehouses(warehouse_id) 
        ON DELETE CASCADE ON UPDATE CASCADE,
        
    -- Ensure one inventory record per product per warehouse
    UNIQUE KEY unique_product_warehouse (product_id, warehouse_id)
);

-- 6. CUSTOMERS TABLE (Independent entity for order management)
CREATE TABLE customers (
    customer_id INT PRIMARY KEY AUTO_INCREMENT,
    customer_name VARCHAR(100) NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    phone VARCHAR(20) NOT NULL,
    address TEXT NOT NULL,
    city VARCHAR(50) NOT NULL,
    country VARCHAR(50) NOT NULL DEFAULT 'USA',
    postal_code VARCHAR(20),
    customer_type ENUM('Individual', 'Business') NOT NULL DEFAULT 'Individual',
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 7. ORDERS TABLE (One-to-Many with customers)
CREATE TABLE orders (
    order_id INT PRIMARY KEY AUTO_INCREMENT,
    customer_id INT NOT NULL,
    order_number VARCHAR(50) NOT NULL UNIQUE,
    order_date DATE NOT NULL DEFAULT (CURRENT_DATE),
    required_date DATE NOT NULL,
    shipped_date DATE NULL,
    order_status ENUM('Pending', 'Processing', 'Shipped', 'Delivered', 'Cancelled') 
        NOT NULL DEFAULT 'Pending',
    total_amount DECIMAL(12,2) NOT NULL DEFAULT 0.00 CHECK (total_amount >= 0),
    shipping_address TEXT NOT NULL,
    notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    
    -- Foreign key constraint
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id) 
        ON DELETE RESTRICT ON UPDATE CASCADE,
        
    -- Business rule: required_date should be after order_date
    CHECK (required_date >= order_date)
);

-- 8. ORDER_ITEMS TABLE (Many-to-Many bridge between orders and products)
CREATE TABLE order_items (
    order_item_id INT PRIMARY KEY AUTO_INCREMENT,
    order_id INT NOT NULL,
    product_id INT NOT NULL,
    quantity INT NOT NULL CHECK (quantity > 0),
    unit_price DECIMAL(10,2) NOT NULL CHECK (unit_price >= 0),
    discount_percent DECIMAL(5,2) NOT NULL DEFAULT 0.00 CHECK (discount_percent >= 0 AND discount_percent <= 100),
    line_total DECIMAL(12,2) GENERATED ALWAYS AS (ROUND(quantity * unit_price * (1 - discount_percent/100), 2)) STORED,
    
    -- Foreign key constraints
    FOREIGN KEY (order_id) REFERENCES orders(order_id) 
        ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY (product_id) REFERENCES products(product_id) 
        ON DELETE RESTRICT ON UPDATE CASCADE,
        
    -- Ensure no duplicate products per order
    UNIQUE KEY unique_product_per_order (order_id, product_id)
);


-- 9. STOCK_MOVEMENTS TABLE (Tracks all inventory changes)
CREATE TABLE stock_movements (
    movement_id INT PRIMARY KEY AUTO_INCREMENT,
    product_id INT NOT NULL,
    warehouse_id INT NOT NULL,
    movement_type ENUM('IN', 'OUT', 'TRANSFER', 'ADJUSTMENT') NOT NULL,
    quantity INT NOT NULL,
    reference_type ENUM('Purchase', 'Sale', 'Return', 'Damage', 'Transfer', 'Adjustment') NOT NULL,
    reference_id INT NULL, 
    movement_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    notes TEXT,
    performed_by VARCHAR(80) NOT NULL,
    
    -- Foreign key constraints
    FOREIGN KEY (product_id) REFERENCES products(product_id) 
        ON DELETE RESTRICT ON UPDATE CASCADE,
    FOREIGN KEY (warehouse_id) REFERENCES warehouses(warehouse_id) 
        ON DELETE RESTRICT ON UPDATE CASCADE
);

-- 10. PURCHASE_ORDERS TABLE (One-to-Many with suppliers)
CREATE TABLE purchase_orders (
    po_id INT PRIMARY KEY AUTO_INCREMENT,
    supplier_id INT NOT NULL,
    po_number VARCHAR(50) NOT NULL UNIQUE,
    po_date DATE NOT NULL DEFAULT (CURRENT_DATE),
    expected_delivery_date DATE NOT NULL,
    actual_delivery_date DATE NULL,
    po_status ENUM('Draft', 'Sent', 'Confirmed', 'Received', 'Cancelled') 
        NOT NULL DEFAULT 'Draft',
    total_amount DECIMAL(12,2) NOT NULL DEFAULT 0.00 CHECK (total_amount >= 0),
    notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    
    -- Foreign key constraint
    FOREIGN KEY (supplier_id) REFERENCES suppliers(supplier_id) 
        ON DELETE RESTRICT ON UPDATE CASCADE,
        
    -- Business rule: expected delivery should be after PO date
    CHECK (expected_delivery_date >= po_date)
);

-- 11. PURCHASE_ORDER_ITEMS TABLE (Many-to-Many bridge)
CREATE TABLE purchase_order_items (
    po_item_id INT PRIMARY KEY AUTO_INCREMENT,
    po_id INT NOT NULL,
    product_id INT NOT NULL,
    quantity INT NOT NULL CHECK (quantity > 0),
    unit_cost DECIMAL(10,2) NOT NULL CHECK (unit_cost >= 0),
    received_quantity INT NOT NULL DEFAULT 0 CHECK (received_quantity >= 0),
    line_total DECIMAL(12,2) GENERATED ALWAYS AS (ROUND(quantity * unit_cost, 2)) STORED,
    
    -- Foreign key constraints
    FOREIGN KEY (po_id) REFERENCES purchase_orders(po_id) 
        ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY (product_id) REFERENCES products(product_id) 
        ON DELETE RESTRICT ON UPDATE CASCADE,
        
    -- Business rule: received quantity cannot exceed ordered quantity
    CHECK (received_quantity <= quantity),
    
    -- Ensure no duplicate products per purchase order
    UNIQUE KEY unique_product_per_po (po_id, product_id)
);

-- INDEXES FOR PERFORMANCE OPTIMIZATION

-- Performance indexes on frequently queried columns
CREATE INDEX idx_products_category ON products(category_id);
CREATE INDEX idx_products_supplier ON products(supplier_id);
CREATE INDEX idx_products_active ON products(is_active);
CREATE INDEX idx_inventory_product ON inventory(product_id);
CREATE INDEX idx_inventory_warehouse ON inventory(warehouse_id);
CREATE INDEX idx_orders_customer ON orders(customer_id);
CREATE INDEX idx_orders_status ON orders(order_status);
CREATE INDEX idx_orders_date ON orders(order_date);
CREATE INDEX idx_stock_movements_product ON stock_movements(product_id);
CREATE INDEX idx_stock_movements_warehouse ON stock_movements(warehouse_id);
CREATE INDEX idx_stock_movements_date ON stock_movements(movement_date);
CREATE INDEX idx_purchase_orders_supplier ON purchase_orders(supplier_id);
CREATE INDEX idx_purchase_orders_status ON purchase_orders(po_status);


-- SAMPLE DATA INSERTION

-- Insert sample suppliers
INSERT INTO suppliers (supplier_name, contact_person, email, phone, address, city, country, postal_code) VALUES
('TechSupply Co.', 'John Smith', 'john@techsupply.com', '+1-555-0101', '123 Tech Street', 'San Francisco', 'USA', '94105'),
('Global Electronics Ltd.', 'Maria Garcia', 'maria@globalelec.com', '+1-555-0102', '456 Innovation Blvd', 'Austin', 'USA', '73301'),
('Office Solutions Inc.', 'David Chen', 'david@officesol.com', '+1-555-0103', '789 Business Ave', 'Chicago', 'USA', '60601'),
('Industrial Parts Direct', 'Sarah Johnson', 'sarah@industrial.com', '+1-555-0104', '321 Factory Lane', 'Detroit', 'USA', '48201');

-- Insert sample categories (with parent-child relationships)
INSERT INTO categories (category_name, description, parent_category_id) VALUES
('Electronics', 'Electronic devices and components', NULL),
('Office Supplies', 'General office and administrative supplies', NULL),
('Industrial Equipment', 'Heavy machinery and industrial tools', NULL),
('Computers', 'Computing devices and accessories', 1),
('Mobile Devices', 'Smartphones and tablets', 1),
('Stationery', 'Writing and paper supplies', 2),
('Furniture', 'Office furniture and fixtures', 2);

-- Insert sample warehouses
INSERT INTO warehouses (warehouse_name, location, manager_name, capacity) VALUES
('Main Warehouse', '1000 Industrial Pkwy, Dallas, TX', 'Robert Wilson', 50000),
('East Coast Distribution', '2000 Harbor Dr, Miami, FL', 'Lisa Anderson', 30000),
('West Coast Hub', '3000 Pacific Ave, Los Angeles, CA', 'Mike Thompson', 40000),
('Central Processing', '4000 Logistics Rd, Kansas City, MO', 'Jennifer Brown', 25000);

-- Insert sample products
INSERT INTO products (product_name, product_code, description, category_id, supplier_id, unit_price, cost_price, min_stock_level, max_stock_level, reorder_level, unit_of_measure) VALUES
('Dell Laptop Pro 15', 'DELL-LP-001', 'Professional 15-inch laptop with Intel i7 processor', 4, 1, 1299.99, 950.00, 5, 100, 15, 'pieces'),
('iPhone 14 Pro', 'APPL-IP-001', 'Apple iPhone 14 Pro 128GB Space Black', 5, 2, 999.99, 750.00, 10, 200, 25, 'pieces'),
('Office Chair Executive', 'CHAIR-EX-001', 'Ergonomic executive office chair with lumbar support', 7, 3, 299.99, 180.00, 20, 500, 50, 'pieces'),
('Wireless Mouse Bluetooth', 'MOUSE-BT-001', 'Bluetooth wireless optical mouse', 4, 1, 45.99, 25.00, 50, 1000, 100, 'pieces'),
('A4 Copy Paper', 'PAPER-A4-001', 'Premium white A4 copy paper 500 sheets per ream', 6, 3, 8.99, 5.50, 100, 2000, 200, 'reams'),
('Industrial Drill Press', 'DRILL-IP-001', 'Heavy-duty industrial drill press 1HP motor', 3, 4, 1599.99, 1200.00, 2, 20, 5, 'pieces');

-- Insert sample customers
INSERT INTO customers (customer_name, email, phone, address, city, country, postal_code, customer_type) VALUES
('Acme Corporation', 'orders@acme.com', '+1-555-1001', '100 Business Plaza', 'New York', 'USA', '10001', 'Business'),
('Tech Startup LLC', 'purchasing@techstartup.com', '+1-555-1002', '200 Innovation Way', 'San Jose', 'USA', '95110', 'Business'),
('John Doe', 'john.doe@email.com', '+1-555-1003', '300 Residential St', 'Phoenix', 'USA', '85001', 'Individual'),
('Global Manufacturing', 'procurement@global.com', '+1-555-1004', '400 Industrial Rd', 'Houston', 'USA', '77001', 'Business');

-- Insert sample inventory records
INSERT INTO inventory (product_id, warehouse_id, quantity_on_hand, quantity_reserved) VALUES
(1, 1, 75, 10),  
(1, 2, 45, 5),    
(2, 1, 150, 25),  
(2, 3, 80, 10),   
(3, 1, 200, 15),  
(3, 4, 125, 8),   
(4, 1, 500, 50), 
(4, 2, 300, 25),  
(5, 1, 800, 100),
(5, 4, 600, 75),
(6, 1, 12, 2),    
(6, 4, 8, 1);     

-- Insert sample orders
INSERT INTO orders (customer_id, order_number, order_date, required_date, order_status, total_amount, shipping_address, notes) VALUES
(1, 'ORD-2024-001', '2024-01-15', '2024-01-25', 'Processing', 15599.85, '100 Business Plaza, New York, NY 10001', 'Rush order for new office setup'),
(2, 'ORD-2024-002', '2024-01-18', '2024-02-01', 'Pending', 3999.96, '200 Innovation Way, San Jose, CA 95110', 'Equipment for development team'),
(3, 'ORD-2024-003', '2024-01-20', '2024-01-30', 'Shipped', 1345.98, '300 Residential St, Phoenix, AZ 85001', 'Personal home office'),
(4, 'ORD-2024-004', '2024-01-22', '2024-02-05', 'Delivered', 8999.94, '400 Industrial Rd, Houston, TX 77001', 'Manufacturing equipment upgrade');

-- Insert sample order items
INSERT INTO order_items (order_id, product_id, quantity, unit_price, discount_percent) VALUES
(1, 1, 10, 1299.99, 5.0),  
(1, 3, 12, 299.99, 0.0),   
(2, 2, 4, 999.99, 0.0),    
(3, 1, 1, 1299.99, 0.0),   
(3, 4, 1, 45.99, 0.0),     
(4, 6, 5, 1599.99, 10.0),  
(4, 3, 5, 299.99, 0.0);

-- Insert sample purchase orders
INSERT INTO purchase_orders (supplier_id, po_number, po_date, expected_delivery_date, po_status, total_amount, notes) VALUES
(1, 'PO-2024-001', '2024-01-10', '2024-01-20', 'Received', 19000.00, 'Quarterly laptop replenishment'),
(2, 'PO-2024-002', '2024-01-12', '2024-01-25', 'Confirmed', 15000.00, 'Mobile device inventory'),
(3, 'PO-2024-003', '2024-01-15', '2024-01-30', 'Sent', 8500.00, 'Office furniture order'),
(4, 'PO-2024-004', '2024-01-18', '2024-02-01', 'Draft', 12000.00, 'Industrial equipment procurement');

-- Insert sample purchase order items
INSERT INTO purchase_order_items (po_id, product_id, quantity, unit_cost, received_quantity) VALUES
(1, 1, 20, 950.00, 20),    
(2, 2, 20, 750.00, 0),    
(3, 3, 30, 180.00, 0),     
(3, 5, 200, 5.50, 0),      
(4, 6, 10, 1200.00, 0);    

-- Insert sample stock movements
INSERT INTO stock_movements (product_id, warehouse_id, movement_type, quantity, reference_type, reference_id, notes, performed_by) VALUES
(1, 1, 'IN', 20, 'Purchase', 1, 'Received from PO-2024-001', 'warehouse_manager'),
(1, 1, 'OUT', 10, 'Sale', 1, 'Sold to Acme Corporation', 'sales_clerk'),
(2, 1, 'IN', 50, 'Purchase', NULL, 'Initial stock setup', 'system_admin'),
(2, 1, 'OUT', 4, 'Sale', 2, 'Sold to Tech Startup LLC', 'sales_clerk'),
(3, 1, 'ADJUSTMENT', -5, 'Damage', NULL, 'Damaged during handling', 'warehouse_supervisor'),
(4, 1, 'TRANSFER', -100, 'Transfer', NULL, 'Transfer to East Coast warehouse', 'logistics_manager'),
(4, 2, 'TRANSFER', 100, 'Transfer', NULL, 'Received from Main warehouse', 'logistics_manager');








