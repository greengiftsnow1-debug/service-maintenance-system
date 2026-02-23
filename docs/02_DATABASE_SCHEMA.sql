-- Service & Maintenance Management System
-- PostgreSQL Database Schema
-- Version: 1.0

-- ============================================================================
-- USERS TABLE - Authentication & Role Management
-- ============================================================================
CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email VARCHAR(255) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    full_name VARCHAR(255) NOT NULL,
    role VARCHAR(50) NOT NULL CHECK (role IN ('manager', 'boss')),
    department VARCHAR(100),
    phone VARCHAR(20),
    is_active BOOLEAN DEFAULT TRUE,
    last_login TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_users_email ON users(email);
CREATE INDEX idx_users_role ON users(role);

-- ============================================================================
-- ASSETS TABLE - Equipment/Machine Inventory
-- ============================================================================
CREATE TABLE assets (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    asset_id VARCHAR(50) UNIQUE NOT NULL,  -- Custom asset code (e.g., AST-2024-001)
    asset_type VARCHAR(100) NOT NULL CHECK (
        asset_type IN ('Machine', 'Computer', 'Car', 'Motor', 'TV', 'Office Equipment', 'Industrial Equipment', 'Other')
    ),
    brand VARCHAR(100) NOT NULL,
    model VARCHAR(100) NOT NULL,
    serial_number VARCHAR(100),
    description TEXT,
    department VARCHAR(100),
    location VARCHAR(200),
    purchase_date DATE,
    purchase_cost DECIMAL(12, 2),
    warranty_expiry DATE,
    assigned_manager_id UUID REFERENCES users(id),
    current_status VARCHAR(50) NOT NULL DEFAULT 'Working' CHECK (
        current_status IN ('Working', 'Under Service', 'Repaired', 'Scrap')
    ),
    notes TEXT,
    is_deleted BOOLEAN DEFAULT FALSE,
    created_by UUID REFERENCES users(id),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_assets_asset_id ON assets(asset_id);
CREATE INDEX idx_assets_asset_type ON assets(asset_type);
CREATE INDEX idx_assets_status ON assets(current_status);
CREATE INDEX idx_assets_manager ON assets(assigned_manager_id);
CREATE INDEX idx_assets_department ON assets(department);

-- ============================================================================
-- SERVICE_TICKETS TABLE - Maintenance & Repair Requests
-- ============================================================================
CREATE TABLE service_tickets (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    ticket_id VARCHAR(50) UNIQUE NOT NULL,  -- Auto-generated: SVC-2024-001
    asset_id UUID NOT NULL REFERENCES assets(id) ON DELETE RESTRICT,
    issue_description TEXT NOT NULL,
    service_type VARCHAR(50) NOT NULL CHECK (service_type IN ('Repair', 'Maintenance', 'Inspection')),
    vendor_name VARCHAR(255),
    vendor_contact VARCHAR(20),
    vendor_email VARCHAR(255),
    start_date DATE NOT NULL,
    expected_completion DATE,
    actual_completion DATE,
    status VARCHAR(50) NOT NULL DEFAULT 'Open' CHECK (
        status IN ('Open', 'In Progress', 'Completed', 'On Hold', 'Cancelled')
    ),
    remarks TEXT,
    created_by UUID NOT NULL REFERENCES users(id),
    updated_by UUID REFERENCES users(id),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_service_tickets_asset ON service_tickets(asset_id);
CREATE INDEX idx_service_tickets_status ON service_tickets(status);
CREATE INDEX idx_service_tickets_vendor ON service_tickets(vendor_name);
CREATE INDEX idx_service_tickets_created_by ON service_tickets(created_by);

-- ============================================================================
-- SERVICE_COSTS TABLE - Detailed Cost Tracking
-- ============================================================================
CREATE TABLE service_costs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    ticket_id UUID NOT NULL REFERENCES service_tickets(id) ON DELETE CASCADE,
    cost_category VARCHAR(100) NOT NULL CHECK (
        cost_category IN ('Labor', 'Parts', 'Transportation', 'Other')
    ),
    amount DECIMAL(12, 2) NOT NULL,
    currency VARCHAR(3) DEFAULT 'USD',
    description TEXT,
    cost_date DATE DEFAULT CURRENT_DATE,
    recorded_by UUID NOT NULL REFERENCES users(id),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_service_costs_ticket ON service_costs(ticket_id);
CREATE INDEX idx_service_costs_cost_date ON service_costs(cost_date);

-- ============================================================================
-- DOCUMENTS TABLE - Bill Management & File Storage
-- ============================================================================
CREATE TABLE documents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    file_name VARCHAR(255) NOT NULL,
    original_file_name VARCHAR(255) NOT NULL,
    file_type VARCHAR(50) NOT NULL CHECK (
        file_type IN ('Bill', 'Service Report', 'Warranty Card', 'Invoice', 'Image', 'Other')
    ),
    file_size BIGINT NOT NULL,
    file_path VARCHAR(500) NOT NULL,  -- S3 URL or local path
    asset_id UUID REFERENCES assets(id) ON DELETE CASCADE,
    ticket_id UUID REFERENCES service_tickets(id) ON DELETE CASCADE,
    uploaded_by UUID NOT NULL REFERENCES users(id),
    is_public BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_documents_asset ON documents(asset_id);
CREATE INDEX idx_documents_ticket ON documents(ticket_id);
CREATE INDEX idx_documents_uploaded_by ON documents(uploaded_by);

-- ============================================================================
-- AUDIT_LOGS TABLE - Change Tracking & Accountability
-- ============================================================================
CREATE TABLE audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id),
    action VARCHAR(100) NOT NULL CHECK (
        action IN ('CREATE', 'UPDATE', 'DELETE', 'VIEW', 'DOWNLOAD', 'LOGIN', 'LOGOUT')
    ),
    entity_type VARCHAR(50) NOT NULL CHECK (
        entity_type IN ('Asset', 'Service', 'Cost', 'Document', 'User')
    ),
    entity_id VARCHAR(100),
    old_values JSONB,  -- Previous values for updates
    new_values JSONB,  -- New values for updates
    ip_address VARCHAR(45),
    user_agent TEXT,
    status VARCHAR(20) DEFAULT 'SUCCESS' CHECK (status IN ('SUCCESS', 'FAILURE')),
    error_message TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_audit_logs_user ON audit_logs(user_id);
CREATE INDEX idx_audit_logs_entity ON audit_logs(entity_type, entity_id);
CREATE INDEX idx_audit_logs_created_at ON audit_logs(created_at DESC);
CREATE INDEX idx_audit_logs_action ON audit_logs(action);

-- ============================================================================
-- VIEWS - Aggregated Data for Reports & Dashboards
-- ============================================================================

-- View: Asset Service History
CREATE VIEW asset_service_summary AS
SELECT 
    a.id,
    a.asset_id,
    a.brand || ' ' || a.model as asset_name,
    a.current_status,
    COUNT(st.id) as total_services,
    COUNT(CASE WHEN st.status = 'Completed' THEN 1 END) as completed_services,
    COUNT(CASE WHEN st.status = 'In Progress' THEN 1 END) as in_progress_services,
    COALESCE(SUM(sc.amount), 0) as total_service_cost,
    MAX(st.actual_completion) as last_service_date
FROM assets a
LEFT JOIN service_tickets st ON a.id = st.asset_id
LEFT JOIN service_costs sc ON st.id = sc.ticket_id
WHERE a.is_deleted = FALSE
GROUP BY a.id, a.asset_id, a.brand, a.model, a.current_status;

-- View: Monthly Cost Summary
CREATE VIEW monthly_cost_summary AS
SELECT 
    DATE_TRUNC('month', sc.cost_date)::DATE as month,
    a.asset_type,
    a.department,
    COUNT(DISTINCT st.id) as service_count,
    SUM(sc.amount) as total_cost,
    AVG(sc.amount) as avg_cost
FROM service_costs sc
JOIN service_tickets st ON sc.ticket_id = st.id
JOIN assets a ON st.asset_id = a.id
WHERE a.is_deleted = FALSE
GROUP BY DATE_TRUNC('month', sc.cost_date), a.asset_type, a.department;

-- View: Vendor Performance
CREATE VIEW vendor_performance AS
SELECT 
    st.vendor_name,
    COUNT(st.id) as total_jobs,
    COUNT(CASE WHEN st.status = 'Completed' THEN 1 END) as completed,
    AVG(EXTRACT(DAY FROM (st.actual_completion - st.start_date))) as avg_days,
    SUM(sc.amount) as total_revenue
FROM service_tickets st
LEFT JOIN service_costs sc ON st.id = sc.ticket_id
WHERE st.vendor_name IS NOT NULL
GROUP BY st.vendor_name
ORDER BY total_revenue DESC;

-- ============================================================================
-- STORED PROCEDURES & FUNCTIONS
-- ============================================================================

-- Function: Generate Asset ID
CREATE OR REPLACE FUNCTION generate_asset_id()
RETURNS VARCHAR AS $$
DECLARE
    v_count INTEGER;
    v_year VARCHAR;
BEGIN
    v_year := TO_CHAR(CURRENT_DATE, 'YYYY');
    SELECT COUNT(*) + 1 INTO v_count FROM assets 
    WHERE asset_id LIKE 'AST-' || v_year || '%';
    RETURN 'AST-' || v_year || '-' || LPAD(v_count::TEXT, 4, '0');
END;
$$ LANGUAGE plpgsql;

-- Function: Generate Service Ticket ID
CREATE OR REPLACE FUNCTION generate_ticket_id()
RETURNS VARCHAR AS $$
DECLARE
    v_count INTEGER;
    v_year VARCHAR;
BEGIN
    v_year := TO_CHAR(CURRENT_DATE, 'YYYY');
    SELECT COUNT(*) + 1 INTO v_count FROM service_tickets 
    WHERE ticket_id LIKE 'SVC-' || v_year || '%';
    RETURN 'SVC-' || v_year || '-' || LPAD(v_count::TEXT, 4, '0');
END;
$$ LANGUAGE plpgsql;

-- Function: Calculate Total Service Cost for Asset
CREATE OR REPLACE FUNCTION get_asset_total_cost(p_asset_id UUID)
RETURNS DECIMAL AS $$
BEGIN
    RETURN COALESCE(
        SUM(sc.amount)
        FROM service_costs sc
        JOIN service_tickets st ON sc.ticket_id = st.id
        WHERE st.asset_id = p_asset_id
    , 0);
END;
$$ LANGUAGE plpgsql;

-- Function: Log Audit Trail
CREATE OR REPLACE FUNCTION log_audit_trail(
    p_user_id UUID,
    p_action VARCHAR,
    p_entity_type VARCHAR,
    p_entity_id VARCHAR,
    p_old_values JSONB DEFAULT NULL,
    p_new_values JSONB DEFAULT NULL
)
RETURNS void AS $$
BEGIN
    INSERT INTO audit_logs (user_id, action, entity_type, entity_id, old_values, new_values)
    VALUES (p_user_id, p_action, p_entity_type, p_entity_id, p_old_values, p_new_values);
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- TRIGGERS
-- ============================================================================

-- Trigger: Update timestamp on asset update
CREATE OR REPLACE FUNCTION update_asset_timestamp()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_asset_updated_at
BEFORE UPDATE ON assets
FOR EACH ROW
EXECUTE FUNCTION update_asset_timestamp();

-- Trigger: Generate asset_id if not provided
CREATE OR REPLACE FUNCTION auto_generate_asset_id()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.asset_id IS NULL THEN
        NEW.asset_id := generate_asset_id();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_auto_asset_id
BEFORE INSERT ON assets
FOR EACH ROW
EXECUTE FUNCTION auto_generate_asset_id();

-- Trigger: Generate ticket_id if not provided
CREATE OR REPLACE FUNCTION auto_generate_ticket_id()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.ticket_id IS NULL THEN
        NEW.ticket_id := generate_ticket_id();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_auto_ticket_id
BEFORE INSERT ON service_tickets
FOR EACH ROW
EXECUTE FUNCTION auto_generate_ticket_id();

-- ============================================================================
-- INITIAL DATA & CONSTRAINTS
-- ============================================================================

-- Sample Users (Passwords: manager123, boss123 - hashed in real app)
INSERT INTO users (email, password_hash, full_name, role, department, phone) VALUES
('manager@company.com', '$2b$10$examplehashedpassword', 'John Manager', 'manager', 'Operations', '+1-555-0101'),
('boss@company.com', '$2b$10$examplehashedpassword', 'Sarah Boss', 'boss', 'Management', '+1-555-0102')
ON CONFLICT (email) DO NOTHING;

-- ============================================================================
-- PERMISSIONS GRANTS
-- ============================================================================

-- Grant usage on schema
GRANT USAGE ON SCHEMA public TO postgres;

-- Grant permissions on tables
GRANT SELECT, INSERT, UPDATE, DELETE ON assets TO postgres;
GRANT SELECT, INSERT, UPDATE ON service_tickets TO postgres;
GRANT SELECT, INSERT ON service_costs TO postgres;
GRANT SELECT, INSERT, DELETE ON documents TO postgres;
GRANT SELECT ON audit_logs TO postgres;

-- Grant permissions on sequences (for auto-increment)
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO postgres;
