-- ============================================================================
-- 03_reconciliation_queries.sql
-- Freight Invoice Data Quality & Reconciliation Audit
-- Detects: (1) Unbilled Shipments, (2) Duplicate Invoices, (3) Rate Variances
-- ============================================================================

-- 1. IDENTIFY UNBILLED SHIPMENTS (LEFT JOIN anti-pattern)
SELECT 
    s.ShipmentID,
    s.CustomerID,
    s.ShipDate,
    s.Miles,
    (s.Miles * r.RatePerMile) AS ExpectedAmount,
    'Unbilled Shipment' AS ExceptionType
FROM dbo.Shipments s
INNER JOIN dbo.Rates r 
    ON s.CustomerID = r.CustomerID
LEFT JOIN dbo.Invoices i 
    ON s.ShipmentID = i.ShipmentID
WHERE i.InvoiceID IS NULL;


-- 2. IDENTIFY DUPLICATE INVOICES (GROUP BY / HAVING aggregation)
SELECT 
    i.ShipmentID,
    COUNT(i.InvoiceID) AS InvoiceCount,
    SUM(i.Amount) AS TotalBilledAmount,
    'Duplicate Invoice' AS ExceptionType
FROM dbo.Invoices i
GROUP BY i.ShipmentID
HAVING COUNT(i.InvoiceID) > 1;


-- 3. IDENTIFY RATE / BILLING VARIANCES (Multi-table JOIN + calculated variance)
SELECT 
    i.InvoiceID,
    s.ShipmentID,
    s.CustomerID,
    s.Miles,
    r.RatePerMile,
    (s.Miles * r.RatePerMile) AS ExpectedAmount,
    i.Amount AS BilledAmount,
    (i.Amount - (s.Miles * r.RatePerMile)) AS VarianceAmount,
    'Rate / Amount Mismatch' AS ExceptionType
FROM dbo.Invoices i
INNER JOIN dbo.Shipments s 
    ON i.ShipmentID = s.ShipmentID
INNER JOIN dbo.Rates r 
    ON s.CustomerID = r.CustomerID
WHERE i.Amount <> (s.Miles * r.RatePerMile);


-- 4. UNIFIED EXCEPTION REPORT & LOGGING TO dbo.InvoiceErrors (CTE + UNION ALL)
WITH InvoiceAudit AS (
    -- Check A: Unbilled shipments
    SELECT 
        s.ShipmentID,
        'Unbilled shipment: no matching invoice found (Expected: $' 
            + CAST(CAST(s.Miles * r.RatePerMile AS DECIMAL(10,2)) AS VARCHAR(20)) + ')' AS Reason
    FROM dbo.Shipments s
    INNER JOIN dbo.Rates r ON s.CustomerID = r.CustomerID
    LEFT JOIN dbo.Invoices i ON s.ShipmentID = i.ShipmentID
    WHERE i.InvoiceID IS NULL

    UNION ALL

    -- Check B: Duplicate invoices
    SELECT 
        i.ShipmentID,
        'Duplicate invoice detected: ' + CAST(COUNT(i.InvoiceID) AS VARCHAR(10)) + ' invoices billed' AS Reason
    FROM dbo.Invoices i
    GROUP BY i.ShipmentID
    HAVING COUNT(i.InvoiceID) > 1

    UNION ALL

    -- Check C: Billing variance
    SELECT 
        s.ShipmentID,
        'Billing variance: billed $' + CAST(i.Amount AS VARCHAR(20)) 
            + ' vs expected $' + CAST(CAST(s.Miles * r.RatePerMile AS DECIMAL(10,2)) AS VARCHAR(20)) AS Reason
    FROM dbo.Invoices i
    INNER JOIN dbo.Shipments s ON i.ShipmentID = s.ShipmentID
    INNER JOIN dbo.Rates r ON s.CustomerID = r.CustomerID
    WHERE i.Amount <> (s.Miles * r.RatePerMile)
)
INSERT INTO dbo.InvoiceErrors (ShipmentID, Reason)
SELECT ShipmentID, Reason
FROM InvoiceAudit;

-- View all logged data quality exceptions
SELECT * FROM dbo.InvoiceErrors ORDER BY ShipmentID;
