-- DROP TABLE IF EXISTS transactions, offers, open_house_attendees, open_houses,
-- appointments, listing_price_history, listings, client_neighborhood_interests,
-- clients, properties, neighborhoods, office_expenses, agent_licenses,
-- agents, employees, offices CASCADE;


-- SQL PROJECT DATABASE SCHEMA Updated
--------

-- CORPORATE (offices, employees, agents, agent_licenses, office_expenses)

CREATE TABLE offices (
    office_id	SERIAL	PRIMARY KEY,
    office_name   VARCHAR(100)	NOT NULL UNIQUE,
    street	VARCHAR(150)	NOT NULL,
    city	VARCHAR(60)	NOT NULL,
    state_code	CHAR(2)	NOT NULL,
    zip_code	VARCHAR(10)	NOT NULL,
    phone	VARCHAR(20), 
    opened_date   DATE	NOT NULL
);

-- Employees (agents and non-agents)
CREATE TABLE employees (
    employee_id	SERIAL	PRIMARY KEY,
    office_id	INT	NOT NULL,
    role_name	VARCHAR(50)	NOT NULL,
    first_name	VARCHAR(50)	NOT NULL,
    last_name	VARCHAR(50)	NOT NULL,
    email	VARCHAR(120)	NOT NULL UNIQUE,
    phone	VARCHAR(20),
    hire_date	DATE	NOT NULL,
    termination_date  DATE,
    employment_type   VARCHAR(10)	NOT NULL,
    annual_base_pay   NUMERIC(12,2)	NOT NULL DEFAULT 0,
    CONSTRAINT chk_emp_type   CHECK (employment_type IN ('Full-time', 'Part-time')),
    CONSTRAINT chk_emp_pay    CHECK (annual_base_pay >= 0),
    CONSTRAINT chk_emp_dates  CHECK (termination_date IS NULL OR termination_date >= hire_date),
    CONSTRAINT chk_emp_email  CHECK (email LIKE '%_@_%._%'),
	FOREIGN KEY (office_id) REFERENCES offices(office_id)
);

-- Agent subtype of employee: agent-only attributes
CREATE TABLE agents (
    employee_id	INT	PRIMARY KEY,
    commission_percent  NUMERIC(4,3)  NOT NULL,   -- share (%) of credited commission paid to the agent ex:0.600
    CONSTRAINT chk_agent_comission_split CHECK (commission_percent > 0 AND commission_percent <= 1),
	FOREIGN KEY (employee_id) REFERENCES employees(employee_id) ON DELETE CASCADE
);

-- Agent licenses
CREATE TABLE agent_licenses (
    license_id	SERIAL	PRIMARY KEY,
    employee_id	INT	NOT NULL,
    state_code	CHAR(2)	NOT NULL,
    license_number   VARCHAR(30)	NOT NULL,
    issue_date	DATE	NOT NULL,
    expiration_date  DATE	NOT NULL,
    CONSTRAINT chk_license_dates CHECK (expiration_date > issue_date),
	FOREIGN KEY (employee_id) REFERENCES agents(employee_id) ON DELETE CASCADE
);

-- Office expenses
CREATE TABLE office_expenses (
    expense_id	SERIAL	PRIMARY KEY,
    office_id	INT	NOT NULL,
    expense_type	VARCHAR(150)	NOT NULL,
    expense_month  DATE	NOT NULL,         
    amount	NUMERIC(12,2)	NOT NULL,
    notes	TEXT,
	FOREIGN KEY (office_id) REFERENCES offices(office_id)
);

-- HOMES AND NEIGHBORHOODS (neighborhoods, properties)

CREATE TABLE neighborhoods (
    neighborhood_id  SERIAL	PRIMARY KEY,
    neighborhood_name VARCHAR(80) NOT NULL,
    city	VARCHAR(60)  NOT NULL,
    state_code	CHAR(2)
);

-- Properties
CREATE TABLE properties (
    property_id	SERIAL	PRIMARY KEY,
    property_type	VARCHAR(150)	NOT NULL,
    neighborhood_id   INT	NOT NULL,
    street	VARCHAR(150)	NOT NULL,
    unit	VARCHAR(20),
    zip_code	VARCHAR(10)	NOT NULL,
    bedrooms	SMALLINT	NOT NULL,
    bathrooms	NUMERIC(3,1)	NOT NULL,
    square_feet	INT,
    year_built	SMALLINT,
    monthly_hoa_fee   NUMERIC(10,2)  NOT NULL DEFAULT 0,  -- HOA or co-op maintenance
    annual_property_tax NUMERIC(12,2),
    CONSTRAINT uq_property_address UNIQUE (street, unit, zip_code),
    CONSTRAINT chk_prop_beds  CHECK (bedrooms >= 0),
    CONSTRAINT chk_prop_baths CHECK (bathrooms >= 0),
    CONSTRAINT chk_prop_sqft  CHECK (square_feet IS NULL OR square_feet > 0),
	FOREIGN KEY (neighborhood_id) REFERENCES neighborhoods(neighborhood_id)
);

-- CLIENTS (clients, client_neighborhood_interests)

CREATE TABLE clients (
    client_id	SERIAL	PRIMARY KEY,
    first_name	VARCHAR(50)	NOT NULL,
    last_name	VARCHAR(50)	NOT NULL,
    email	VARCHAR(120),
    phone	VARCHAR(20),
    CONSTRAINT chk_client_contact CHECK (email IS NOT NULL OR phone IS NOT NULL)
);

-- Neighborhoods a buyer or renter is interested in (storing for easy recommendations)
CREATE TABLE client_neighborhood_interests (
    client_id	INT	NOT NULL,
    neighborhood_id  INT	NOT NULL,
    interest_type	VARCHAR(10)  NOT NULL,
    max_budget	NUMERIC(12,2),
    added_date	DATE	NOT NULL DEFAULT CURRENT_DATE,
    CONSTRAINT chk_interest_type CHECK (interest_type IN ('Buy', 'Rent')),
    CONSTRAINT chk_interest_budget CHECK (max_budget IS NULL OR max_budget > 0),
	PRIMARY KEY (client_id, neighborhood_id, interest_type),
	FOREIGN KEY (client_id) REFERENCES clients(client_id) ON DELETE CASCADE,
	FOREIGN KEY (neighborhood_id) REFERENCES neighborhoods(neighborhood_id)
);

-- LISTINGS  (listings, listing_price_history)

-- Note: a home can be listed many times, for sale or for rent
CREATE TABLE listings (
    listing_id	SERIAL	PRIMARY KEY,
    property_id	INT	NOT NULL,
    owner_client_id   INT	NOT NULL,   
    employee_id  INT	NOT NULL,
    listing_type	VARCHAR(4)   NOT NULL,
    list_date	DATE	NOT NULL,
    off_market_date   DATE,
    status            VARCHAR(15)  NOT NULL DEFAULT 'Active',
    CONSTRAINT chk_listing_type   CHECK (listing_type IN ('Sale', 'Rent')),
    CONSTRAINT chk_listing_status CHECK (status IN ('Active', 'Pending', 'Sold', 'Rented', 'Withdrawn')),
    CONSTRAINT chk_listing_dates  CHECK (off_market_date IS NULL OR off_market_date >= list_date),
    CONSTRAINT chk_listing_closed CHECK (
        (status IN ('Active', 'Pending') AND off_market_date IS NULL) OR
        (status NOT IN ('Active', 'Pending') AND off_market_date IS NOT NULL)),
	FOREIGN KEY (property_id) REFERENCES properties(property_id),
	FOREIGN KEY (owner_client_id) REFERENCES clients(client_id),
	FOREIGN KEY (employee_id) REFERENCES agents(employee_id)
);

-- Listing price history
CREATE TABLE listing_price_history (
    listing_id	INT	NOT NULL,
    effective_date	DATE	NOT NULL,
    asking_price	NUMERIC(12,2)  NOT NULL,
	off_market_date	DATE,
	status	VARCHAR(150)	NOT NULL,
    PRIMARY KEY (listing_id, effective_date),
    CONSTRAINT chk_asking_price CHECK (asking_price > 0),
	CONSTRAINT	chk_status	CHECK (status in ('Active', 'Pending', 'Sold', 'Rented', 'Withdrawn')),
	FOREIGN KEY (listing_id) REFERENCES listings(listing_id)
);

-- SHOWINGS/OPEN HOUSES (appointments, open_houses, open_house_attendences)

CREATE TABLE appointments (
    appointment_id	SERIAL	PRIMARY KEY,
    listing_id	INT	NOT NULL,
    employee_id	INT	NOT NULL,
    client_id	INT	NOT NULL,
    appointment_type  VARCHAR(15)  NOT NULL DEFAULT 'Showing',
    start_time	TIMESTAMP	NOT NULL,
    status	VARCHAR(10)  NOT NULL DEFAULT 'Scheduled',
    CONSTRAINT chk_appt_type   CHECK (appointment_type IN ('Showing', 'Consultation', 'Inspection')),
    CONSTRAINT chk_appt_status CHECK (status IN ('Scheduled', 'Completed', 'Canceled', 'No-show')),
	FOREIGN KEY (listing_id) REFERENCES listings(listing_id),
	FOREIGN KEY (employee_id) REFERENCES agents(employee_id),
	FOREIGN KEY (client_id) REFERENCES clients(client_id)
);

CREATE TABLE open_houses (
    open_house_id  SERIAL	PRIMARY KEY,
    listing_id	INT	NOT NULL,
    host_agent_id  INT	NOT NULL,
    start_time	TIMESTAMP  NOT NULL,
    end_time	TIMESTAMP  NOT NULL,
    CONSTRAINT chk_time_openhouse CHECK (end_time > start_time),
	FOREIGN KEY (listing_id) REFERENCES listings(listing_id),
	FOREIGN KEY (host_agent_id) REFERENCES agents(employee_id)
);

CREATE TABLE open_house_attendees (
    open_house_id  INT  NOT NULL,
    client_id	INT  NOT NULL,
    PRIMARY KEY (open_house_id, client_id),
	FOREIGN KEY (open_house_id) REFERENCES open_houses(open_house_id) ON DELETE CASCADE,
	FOREIGN KEY (client_id) REFERENCES clients(client_id) 
);

-- OFFERS AND TRANSACTIONS (offers, transactions) 

CREATE TABLE offers ( -- need to focus on many to many relationships 
    offer_id	SERIAL	PRIMARY KEY,
    listing_id	INT	NOT NULL,
    client_id INT	NOT NULL,  
    offer_date	DATE	NOT NULL,
    offer_amount	NUMERIC(12,2)	NOT NULL,
    status	VARCHAR(10)	NOT NULL DEFAULT 'Submitted',
    open_house_id   INT,
    appointment_id  INT,
    CONSTRAINT chk_offer_amount CHECK (offer_amount > 0),
    CONSTRAINT chk_offer_status CHECK (status IN ('Submitted', 'Countered', 'Accepted', 'Rejected', 'Withdrawn')),
	FOREIGN KEY (listing_id) REFERENCES listings(listing_id),
	FOREIGN KEY (client_id) REFERENCES clients(client_id),
	FOREIGN KEY (open_house_id) REFERENCES open_houses(open_house_id),
	FOREIGN KEY (appointment_id) REFERENCES appointments(appointment_id)
);

-- Transactions
CREATE TABLE transactions (
    transaction_id    SERIAL	PRIMARY KEY,
    offer_id	INT	NOT NULL,
    close_date	DATE	NOT NULL,
    final_price	NUMERIC(12,2)	NOT NULL,  -- sale price, or monthly rent for a lease
    gross_commission	NUMERIC(12,2)	NOT NULL,  -- total fee earned 
    lease_start	DATE,
    lease_end	DATE,
    CONSTRAINT chk_txn_price	CHECK (final_price > 0),
    CONSTRAINT chk_txn_commission	CHECK (gross_commission >= 0),
	FOREIGN KEY (offer_id) REFERENCES offers(offer_id)
);