SET NOCOUNT ON;
SET XACT_ABORT ON;

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'stg')
    EXEC(N'CREATE SCHEMA stg');

/*
    This table intentionally preserves the denormalized source shape.
    Data cleansing and business corrections do not happen here.
*/
IF OBJECT_ID(N'stg.crm_sales_flat', N'U') IS NULL
BEGIN
    CREATE TABLE stg.crm_sales_flat
    (
        opportunity_id      nvarchar(20)  NOT NULL,
        sales_agent         nvarchar(100) NOT NULL,
        manager             nvarchar(100) NOT NULL,
        regional_office     nvarchar(50)  NOT NULL,
        product             nvarchar(100) NOT NULL,
        series              nvarchar(50)  NULL,
        sales_price         decimal(18,2) NULL,
        account             nvarchar(100) NULL,
        sector              nvarchar(50)  NULL,
        year_established    smallint      NULL,
        revenue             decimal(18,2) NULL,
        employees           int           NULL,
        office_location     nvarchar(100) NULL,
        subsidiary_of       nvarchar(100) NULL,
        deal_stage          nvarchar(30)  NOT NULL,
        engage_date         date          NULL,
        close_date          date          NULL,
        close_value         decimal(18,2) NULL,
        loaded_at_utc       datetime2(0)  NOT NULL
            CONSTRAINT DF_stg_crm_sales_flat_loaded_at DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PK_stg_crm_sales_flat PRIMARY KEY (opportunity_id)
    );
END;

SELECT
    SCHEMA_NAME(t.schema_id) AS schema_name,
    t.name AS table_name,
    COUNT(c.column_id) AS column_count
FROM sys.tables AS t
INNER JOIN sys.columns AS c
    ON c.object_id = t.object_id
WHERE t.object_id = OBJECT_ID(N'stg.crm_sales_flat')
GROUP BY t.schema_id, t.name;
