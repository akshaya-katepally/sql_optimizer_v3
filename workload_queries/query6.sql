WITH target_currencies AS (
    -- CROSS JOIN row generator instead of a lookup table
    SELECT COLUMN_VALUE AS target_ccy
    FROM TABLE(SYS.ODCIVARCHAR2LIST('USD','EUR','GBP','JPY','INR'))
),
period_end_rates AS (
    -- Inline view — blocks predicate pushdown from outer query
    SELECT
        r.from_currency,
        r.to_currency,
        r.conversion_type,
        TRUNC(r.conversion_date, 'MM')                       AS rate_month,
        r.conversion_rate,
        r.conversion_date,
        LAST_VALUE(r.conversion_rate) OVER (
            PARTITION BY r.from_currency, r.to_currency,
                         r.conversion_type,
                         TRUNC(r.conversion_date,'MM')
            ORDER BY r.conversion_date
            ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
        )                                                    AS month_end_rate
    FROM ebs_gl_daily_rates r
    WHERE r.status_code = 'C'
      AND r.conversion_type IN ('Corporate','Period End','Spot')
),
ledger_period_balances AS (
    SELECT
        hdr.ledger_id,
        ldgr.name                                            AS ledger_name,
        ldgr.currency_code                                   AS source_currency,
        ldgr.period_set_name,
        hdr.period_name,
        prd.period_year,
        prd.period_num,
        prd.end_date                                         AS period_end_date,
        lin.code_combination_id,
        dgs.account_type_code,
        dgs.segment1,
        dgs.segment2,
        dgs.segment3,
        dgs.segment3_description                             AS account_desc,
        -- Complex CASE inside GROUP BY — re-evaluated per row
        CASE
            WHEN dgs.account_type_code IN ('A','L','O') THEN 'Balance Sheet'
            WHEN dgs.account_type_code IN ('E','R')     THEN 'Income Statement'
            ELSE 'Other'
        END                                                  AS statement_type,
        NVL(SUM(CASE WHEN hdr.actual_flag='A' THEN lin.accounted_dr ELSE 0 END),0)  AS actual_dr,
        NVL(SUM(CASE WHEN hdr.actual_flag='A' THEN lin.accounted_cr ELSE 0 END),0)  AS actual_cr,
        NVL(SUM(CASE WHEN hdr.actual_flag='B' THEN lin.accounted_dr ELSE 0 END),0)  AS budget_dr,
        NVL(SUM(CASE WHEN hdr.actual_flag='B' THEN lin.accounted_cr ELSE 0 END),0)  AS budget_cr,
        MAX(hdr.last_update_date)                            AS max_hdr_update,
        MAX(lin.last_update_date)                            AS max_lin_update
    FROM
        ebs_gl_je_headers  hdr
        JOIN ebs_gl_je_lines   lin  ON lin.je_header_id      = hdr.je_header_id
        JOIN ebs_gl_ledgers    ldgr ON ldgr.ledger_id         = hdr.ledger_id
        JOIN ebs_gl_periods    prd  ON prd.period_name        = hdr.period_name
                                    AND prd.period_set_name   = ldgr.period_set_name
        JOIN dim_gl_segments   dgs  ON dgs.code_combination_id = lin.code_combination_id
    WHERE
        hdr.status  = 'P'
        AND prd.adjustment_period_flag = 'N'
    GROUP BY
        hdr.ledger_id, ldgr.name, ldgr.currency_code, ldgr.period_set_name,
        hdr.period_name, prd.period_year, prd.period_num, prd.end_date,
        lin.code_combination_id, dgs.account_type_code,
        dgs.segment1, dgs.segment2, dgs.segment3, dgs.segment3_description,
        CASE WHEN dgs.account_type_code IN ('A','L','O') THEN 'Balance Sheet'
             WHEN dgs.account_type_code IN ('E','R')     THEN 'Income Statement'
             ELSE 'Other' END
),
-- FULL OUTER JOIN between two large aggregated result sets
actual_vs_budget AS (
    SELECT
        NVL(a.ledger_id,        b.ledger_id)                AS ledger_id,
        NVL(a.ledger_name,      b.ledger_name)              AS ledger_name,
        NVL(a.source_currency,  b.source_currency)          AS source_currency,
        NVL(a.period_name,      b.period_name)              AS period_name,
        NVL(a.period_year,      b.period_year)              AS period_year,
        NVL(a.period_num,       b.period_num)               AS period_num,
        NVL(a.period_end_date,  b.period_end_date)          AS period_end_date,
        NVL(a.code_combination_id, b.code_combination_id)   AS code_combination_id,
        NVL(a.account_type_code,   b.account_type_code)     AS account_type_code,
        NVL(a.segment1,         b.segment1)                 AS segment1,
        NVL(a.segment2,         b.segment2)                 AS segment2,
        NVL(a.segment3,         b.segment3)                 AS segment3,
        NVL(a.account_desc,     b.account_desc)             AS account_desc,
        NVL(a.statement_type,   b.statement_type)           AS statement_type,
        NVL(a.actual_dr,  0)                                AS actual_dr,
        NVL(a.actual_cr,  0)                                AS actual_cr,
        NVL(a.actual_dr,  0) - NVL(a.actual_cr,  0)        AS net_actual,
        NVL(b.budget_dr,  0)                                AS budget_dr,
        NVL(b.budget_cr,  0)                                AS budget_cr,
        NVL(b.budget_dr,  0) - NVL(b.budget_cr,  0)        AS net_budget,
        NVL(a.max_hdr_update, b.max_hdr_update)             AS max_update
    FROM
        -- Left side: Actuals only
        (SELECT * FROM ledger_period_balances WHERE account_type_code IS NOT NULL
           AND (actual_dr <> 0 OR actual_cr <> 0)) a
        FULL OUTER JOIN
        -- Right side: Budget only — same CTE, second scan
        (SELECT * FROM ledger_period_balances WHERE account_type_code IS NOT NULL
           AND (budget_dr <> 0 OR budget_cr <> 0)) b
        ON  a.ledger_id            = b.ledger_id
        AND a.period_name          = b.period_name
        AND a.code_combination_id  = b.code_combination_id
)
SELECT
    avb.ledger_id,
    avb.ledger_name,
    avb.source_currency,
    tc.target_ccy,
    avb.period_name,
    avb.period_year,
    avb.period_num,
    avb.period_end_date,
    avb.segment1,
    avb.segment2,
    avb.segment3,
    avb.account_desc,
    avb.statement_type,
    avb.account_type_code,
    avb.net_actual                                           AS net_actual_src,
    avb.net_budget                                           AS net_budget_src,
    avb.net_actual - avb.net_budget                         AS actual_vs_budget_variance,
    -- Three separate scalar subqueries per row for different rate types
    (SELECT per.month_end_rate FROM period_end_rates per
     WHERE  per.from_currency  = avb.source_currency
       AND  per.to_currency    = tc.target_ccy
       AND  per.conversion_type = 'Period End'
       AND  per.rate_month      = TRUNC(avb.period_end_date,'MM')
       AND  ROWNUM = 1)                                      AS period_end_rate,
    (SELECT per2.month_end_rate FROM period_end_rates per2
     WHERE  per2.from_currency  = avb.source_currency
       AND  per2.to_currency    = tc.target_ccy
       AND  per2.conversion_type = 'Corporate'
       AND  per2.rate_month      = TRUNC(avb.period_end_date,'MM')
       AND  ROWNUM = 1)                                      AS corporate_rate,
    (SELECT per3.month_end_rate FROM period_end_rates per3
     WHERE  per3.from_currency  = avb.source_currency
       AND  per3.to_currency    = tc.target_ccy
       AND  per3.conversion_type = 'Spot'
       AND  per3.rate_month      = TRUNC(avb.period_end_date,'MM')
       AND  ROWNUM = 1)                                      AS spot_rate,
    -- Converted amounts using period-end rate (repeated subquery)
    avb.net_actual * NVL(
        (SELECT per4.month_end_rate FROM period_end_rates per4
         WHERE  per4.from_currency   = avb.source_currency
           AND  per4.to_currency     = tc.target_ccy
           AND  per4.conversion_type = 'Period End'
           AND  per4.rate_month      = TRUNC(avb.period_end_date,'MM')
           AND  ROWNUM = 1),
        1)                                                   AS net_actual_converted,
    avb.net_budget * NVL(
        (SELECT per5.month_end_rate FROM period_end_rates per5
         WHERE  per5.from_currency   = avb.source_currency
           AND  per5.to_currency     = tc.target_ccy
           AND  per5.conversion_type = 'Period End'
           AND  per5.rate_month      = TRUNC(avb.period_end_date,'MM')
           AND  ROWNUM = 1),
        1)                                                   AS net_budget_converted,
    prd_st.closing_status                                    AS period_closing_status,
    GREATEST(
        avb.max_update,
        NVL(prd_st.last_update_date, avb.max_update)
    )                                                        AS src_last_update_date
FROM
    actual_vs_budget              avb
    CROSS JOIN target_currencies  tc             -- Cross join to 5 currencies
    LEFT JOIN ebs_gl_period_statuses prd_st
        ON  prd_st.ledger_id      = avb.ledger_id
        AND prd_st.period_name    = avb.period_name
        AND prd_st.application_id = 101
WHERE
    avb.source_currency <> tc.target_ccy         -- Exclude same-currency rows
ORDER BY
    -- Non-indexed computed expression in ORDER BY
    avb.period_year * 100 + avb.period_num,
    avb.ledger_id,
    avb.statement_type,
    avb.segment1,
    avb.segment2,
    avb.segment3
;
