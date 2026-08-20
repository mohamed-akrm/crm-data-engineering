SET NOCOUNT ON;
SET XACT_ABORT ON;

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'stg')
    EXEC(N'CREATE SCHEMA stg');

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'crm')
    EXEC(N'CREATE SCHEMA crm');

/*
    Staging tables mirror the source CSV files.
    No cleansing or business-key replacement happens in this layer.
*/
IF OBJECT_ID(N'stg.accounts', N'U') IS NULL
BEGIN
    CREATE TABLE stg.accounts
    (
        account             nvarchar(100) NOT NULL,
        sector              nvarchar(50)  NOT NULL,
        year_established    smallint      NULL,
        revenue             decimal(18,2) NULL,
        employees           int           NULL,
        office_location     nvarchar(100) NULL,
        subsidiary_of       nvarchar(100) NULL,
        CONSTRAINT PK_stg_accounts PRIMARY KEY (account)
    );
END;

IF OBJECT_ID(N'stg.products', N'U') IS NULL
BEGIN
    CREATE TABLE stg.products
    (
        product             nvarchar(100) NOT NULL,
        series              nvarchar(50)  NOT NULL,
        sales_price         decimal(18,2) NOT NULL,
        CONSTRAINT PK_stg_products PRIMARY KEY (product)
    );
END;

IF OBJECT_ID(N'stg.sales_teams', N'U') IS NULL
BEGIN
    CREATE TABLE stg.sales_teams
    (
        sales_agent         nvarchar(100) NOT NULL,
        manager             nvarchar(100) NOT NULL,
        regional_office     nvarchar(50)  NOT NULL,
        CONSTRAINT PK_stg_sales_teams PRIMARY KEY (sales_agent)
    );
END;

IF OBJECT_ID(N'stg.sales_pipeline', N'U') IS NULL
BEGIN
    CREATE TABLE stg.sales_pipeline
    (
        opportunity_id      nvarchar(20)  NOT NULL,
        sales_agent         nvarchar(100) NOT NULL,
        product             nvarchar(100) NOT NULL,
        account             nvarchar(100) NULL,
        deal_stage          nvarchar(30)  NOT NULL,
        engage_date         date          NULL,
        close_date          date          NULL,
        close_value         decimal(18,2) NULL,
        CONSTRAINT PK_stg_sales_pipeline PRIMARY KEY (opportunity_id)
    );
END;

/* Normalized CRM source model. */
IF OBJECT_ID(N'crm.sectors', N'U') IS NULL
BEGIN
    CREATE TABLE crm.sectors
    (
        sector_id           int IDENTITY(1,1) NOT NULL,
        sector_name         nvarchar(50) NOT NULL,
        CONSTRAINT PK_crm_sectors PRIMARY KEY (sector_id),
        CONSTRAINT UQ_crm_sectors_name UNIQUE (sector_name)
    );
END;

IF OBJECT_ID(N'crm.accounts', N'U') IS NULL
BEGIN
    CREATE TABLE crm.accounts
    (
        account_id          int IDENTITY(1,1) NOT NULL,
        account_name        nvarchar(100) NOT NULL,
        sector_id           int NOT NULL,
        year_established    smallint NULL,
        revenue             decimal(18,2) NULL,
        employees           int NULL,
        office_location     nvarchar(100) NULL,
        parent_account_id   int NULL,
        CONSTRAINT PK_crm_accounts PRIMARY KEY (account_id),
        CONSTRAINT UQ_crm_accounts_name UNIQUE (account_name),
        CONSTRAINT FK_crm_accounts_sector
            FOREIGN KEY (sector_id) REFERENCES crm.sectors(sector_id),
        CONSTRAINT FK_crm_accounts_parent
            FOREIGN KEY (parent_account_id) REFERENCES crm.accounts(account_id),
        CONSTRAINT CK_crm_accounts_year
            CHECK (year_established IS NULL OR year_established BETWEEN 1800 AND 2100),
        CONSTRAINT CK_crm_accounts_revenue
            CHECK (revenue IS NULL OR revenue >= 0),
        CONSTRAINT CK_crm_accounts_employees
            CHECK (employees IS NULL OR employees >= 0)
    );
END;

IF OBJECT_ID(N'crm.product_series', N'U') IS NULL
BEGIN
    CREATE TABLE crm.product_series
    (
        series_id           int IDENTITY(1,1) NOT NULL,
        series_name         nvarchar(50) NOT NULL,
        CONSTRAINT PK_crm_product_series PRIMARY KEY (series_id),
        CONSTRAINT UQ_crm_product_series_name UNIQUE (series_name)
    );
END;

IF OBJECT_ID(N'crm.products', N'U') IS NULL
BEGIN
    CREATE TABLE crm.products
    (
        product_id          int IDENTITY(1,1) NOT NULL,
        product_name        nvarchar(100) NOT NULL,
        series_id           int NOT NULL,
        sales_price         decimal(18,2) NOT NULL,
        CONSTRAINT PK_crm_products PRIMARY KEY (product_id),
        CONSTRAINT UQ_crm_products_name UNIQUE (product_name),
        CONSTRAINT FK_crm_products_series
            FOREIGN KEY (series_id) REFERENCES crm.product_series(series_id),
        CONSTRAINT CK_crm_products_price CHECK (sales_price >= 0)
    );
END;

IF OBJECT_ID(N'crm.regional_offices', N'U') IS NULL
BEGIN
    CREATE TABLE crm.regional_offices
    (
        regional_office_id  int IDENTITY(1,1) NOT NULL,
        regional_office_name nvarchar(50) NOT NULL,
        CONSTRAINT PK_crm_regional_offices PRIMARY KEY (regional_office_id),
        CONSTRAINT UQ_crm_regional_offices_name UNIQUE (regional_office_name)
    );
END;

IF OBJECT_ID(N'crm.managers', N'U') IS NULL
BEGIN
    CREATE TABLE crm.managers
    (
        manager_id          int IDENTITY(1,1) NOT NULL,
        manager_name        nvarchar(100) NOT NULL,
        regional_office_id  int NOT NULL,
        CONSTRAINT PK_crm_managers PRIMARY KEY (manager_id),
        CONSTRAINT UQ_crm_managers_name UNIQUE (manager_name),
        CONSTRAINT FK_crm_managers_office
            FOREIGN KEY (regional_office_id)
            REFERENCES crm.regional_offices(regional_office_id)
    );
END;

IF OBJECT_ID(N'crm.sales_agents', N'U') IS NULL
BEGIN
    CREATE TABLE crm.sales_agents
    (
        sales_agent_id      int IDENTITY(1,1) NOT NULL,
        sales_agent_name    nvarchar(100) NOT NULL,
        manager_id          int NOT NULL,
        CONSTRAINT PK_crm_sales_agents PRIMARY KEY (sales_agent_id),
        CONSTRAINT UQ_crm_sales_agents_name UNIQUE (sales_agent_name),
        CONSTRAINT FK_crm_sales_agents_manager
            FOREIGN KEY (manager_id) REFERENCES crm.managers(manager_id)
    );
END;

IF OBJECT_ID(N'crm.deal_stages', N'U') IS NULL
BEGIN
    CREATE TABLE crm.deal_stages
    (
        deal_stage_id       tinyint IDENTITY(1,1) NOT NULL,
        deal_stage_name     nvarchar(30) NOT NULL,
        CONSTRAINT PK_crm_deal_stages PRIMARY KEY (deal_stage_id),
        CONSTRAINT UQ_crm_deal_stages_name UNIQUE (deal_stage_name)
    );
END;

IF OBJECT_ID(N'crm.sales_opportunities', N'U') IS NULL
BEGIN
    CREATE TABLE crm.sales_opportunities
    (
        opportunity_id      nvarchar(20) NOT NULL,
        sales_agent_id      int NOT NULL,
        product_id          int NULL,
        source_product_name nvarchar(100) NOT NULL,
        account_id          int NULL,
        deal_stage_id       tinyint NOT NULL,
        engage_date         date NULL,
        close_date          date NULL,
        close_value         decimal(18,2) NULL,
        CONSTRAINT PK_crm_sales_opportunities PRIMARY KEY (opportunity_id),
        CONSTRAINT FK_crm_opportunities_agent
            FOREIGN KEY (sales_agent_id) REFERENCES crm.sales_agents(sales_agent_id),
        CONSTRAINT FK_crm_opportunities_product
            FOREIGN KEY (product_id) REFERENCES crm.products(product_id),
        CONSTRAINT FK_crm_opportunities_account
            FOREIGN KEY (account_id) REFERENCES crm.accounts(account_id),
        CONSTRAINT FK_crm_opportunities_stage
            FOREIGN KEY (deal_stage_id) REFERENCES crm.deal_stages(deal_stage_id),
        CONSTRAINT CK_crm_opportunities_dates
            CHECK (close_date IS NULL OR engage_date IS NULL OR close_date >= engage_date),
        CONSTRAINT CK_crm_opportunities_value
            CHECK (close_value IS NULL OR close_value >= 0)
    );
END;

SELECT
    s.name AS schema_name,
    t.name AS table_name
FROM sys.tables AS t
INNER JOIN sys.schemas AS s
    ON s.schema_id = t.schema_id
WHERE s.name IN (N'stg', N'crm')
ORDER BY s.name, t.name;
