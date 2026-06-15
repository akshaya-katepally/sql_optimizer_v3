WITH latest_rates AS (
    -- Blocking view — optimizer cannot push predicates inside
    SELECT
        r.from_currency,
        r.to_currency,
        r.conversion_type,
        r.conversion_date,
        r.conversion_rate,
        ROW_NUMBER() OVER (
            PARTITION BY r.from_currency, r.to_currency, r.conversion_type,
                         TRUNC(r.conversion_date, 'MM')
            ORDER BY     r.conversion_date DESC
        )                                                    AS rn
    FROM ebs_gl_daily_rates r
    WHERE r.status_code = 'C'
),
actual_journals AS (
    SELECT
        hdr.je_header_id,
        hdr.je_batch_id,
        hdr.ledger_id,
        hdr.period_name,
        hdr.currency_code                                    AS entered_currency,
        hdr.je_category,
        hdr.je_source,
        hdr.actual_flag,
        'ACTUAL'                                             AS journal_type,
        lin.je_line_num,
        lin.code_combination_id,
        lin.entered_dr,
        lin.entered_cr,
        lin.accounted_dr,
        lin.accounted_cr,
        lin.description                                      AS line_desc,
        hdr.last_update_date
    FROM ebs_gl_je_headers hdr
    JOIN ebs_gl_je_lines   lin ON lin.je_header_id = hdr.je_header_id
    WHERE hdr.actual_flag = 'A' AND hdr.status = 'P'
),
budget_journals AS (
    -- Same base tables, second full pass — optimization: UNION to single scan
    SELECT
        hdr.je_header_id,
        hdr.je_batch_id,
        hdr.ledger_id,
        hdr.period_name,
        hdr.currency_code                                    AS entered_currency,
        hdr.je_category,
        hdr.je_source,
        hdr.actual_flag,
        'BUDGET'                                             AS journal_type,
        lin.je_line_num,
        lin.code_combination_id,
        lin.entered_dr,
        lin.entered_cr,
        lin.accounted_dr,
        lin.accounted_cr,
        lin.description                                      AS line_desc,
        hdr.last_update_date
    FROM ebs_gl_je_headers hdr
    JOIN ebs_gl_je_lines   lin ON lin.je_header_id = hdr.je_header_id
    WHERE hdr.actual_flag = 'B'
),
encumbrance_journals AS (
    -- Third full pass
    SELECT
        hdr.je_header_id,
        hdr.je_batch_id,
        hdr.ledger_id,
        hdr.period_name,
        hdr.currency_code                                    AS entered_currency,
        hdr.je_category,
        hdr.je_source,
        hdr.actual_flag,
        'ENCUMBRANCE'                                        AS journal_type,
        lin.je_line_num,
        lin.code_combination_id,
        lin.entered_dr,
        lin.entered_cr,
        lin.accounted_dr,
        lin.accounted_cr,
        lin.description                                      AS line_desc,
        hdr.last_update_date
    FROM ebs_gl_je_headers hdr
    JOIN ebs_gl_je_lines   lin ON lin.je_header_id = hdr.je_header_id
    WHERE hdr.actual_flag = 'E'
),
all_journals AS (
    SELECT * FROM actual_journals
    UNION ALL
    SELECT * FROM budget_journals
    UNION ALL
    SELECT * FROM encumbrance_journals
)
SELECT
    aj.journal_type,
    aj.je_header_id,
    aj.je_batch_id,
    bat.name                                                 AS batch_name,
    aj.ledger_id,
    ldgr.name                                                AS ledger_name,
    ldgr.currency_code                                       AS ledger_currency,
    aj.entered_currency,
    aj.je_category,
    aj.je_source,
    aj.period_name,
    prd.period_year,
    prd.period_num,
    -- Non-SARGable: function on join column
    TO_DATE('01-' || aj.period_name, 'DD-MON-YYYY')         AS period_date,
    aj.code_combination_id,
    dgs.segment1 || '-' || dgs.segment2 || '-' || dgs.segment3 AS account_string,
    dgs.account_type,
    aj.line_desc,
    aj.entered_dr,
    aj.entered_cr,
    aj.entered_dr - aj.entered_cr                            AS net_entered,
    aj.accounted_dr,
    aj.accounted_cr,
    aj.accounted_dr - aj.accounted_cr                        AS net_accounted,
    -- Row-level rate lookup — N+1 pattern
    (SELECT lr.conversion_rate
     FROM   latest_rates lr
     WHERE  lr.from_currency   = aj.entered_currency
       AND  lr.to_currency     = 'USD'
       AND  lr.conversion_type = 'Corporate'
       AND  lr.rn              = 1
       AND  TRUNC(lr.conversion_date,'MM') = TRUNC(TO_DATE('01-'||aj.period_name,'DD-MON-YYYY'),'MM')
       AND  ROWNUM = 1)                                      AS usd_rate,
    aj.entered_dr *
    NVL(NVL(
        (SELECT lr2.conversion_rate FROM latest_rates lr2
         WHERE  lr2.from_currency = aj.entered_currency AND lr2.to_currency='USD'
           AND  lr2.conversion_type='Corporate' AND lr2.rn=1
           AND  TRUNC(lr2.conversion_date,'MM')=TRUNC(TO_DATE('01-'||aj.period_name,'DD-MON-YYYY'),'MM')
           AND  ROWNUM=1),
        -- Chained NVL fallback
        (SELECT lr3.conversion_rate FROM latest_rates lr3
         WHERE  lr3.from_currency = aj.entered_currency AND lr3.to_currency='USD'
           AND  lr3.conversion_type='Spot' AND lr3.rn=1 AND ROWNUM=1)),
    1)                                                       AS entered_dr_usd,
    -- Cartesian risk: DIM_GL_JOURNAL joined only on header id
    dgj.batch_name                                           AS dim_batch_name,
    dgj.je_catg                                              AS dim_category,
    dgj.gl_period_closed_flag,
    GREATEST(
        aj.last_update_date,
        NVL(ldgr.last_update_date, aj.last_update_date),
        NVL(prd.last_update_date,  aj.last_update_date),
        NVL(dgs.etl_last_update_date, aj.last_update_date)
    )                                                        AS src_last_update_date
FROM
    all_journals              aj
    LEFT JOIN ebs_gl_je_batches  bat  ON  bat.je_batch_id   = aj.je_batch_id
    LEFT JOIN ebs_gl_ledgers     ldgr ON  ldgr.ledger_id    = aj.ledger_id
    LEFT JOIN ebs_gl_periods     prd  ON  prd.period_name   = aj.period_name
                                      AND prd.period_set_name = ldgr.period_set_name
    LEFT JOIN dim_gl_segments    dgs  ON  dgs.code_combination_id = aj.code_combination_id
    LEFT JOIN dim_gl_journal     dgj  ON  dgj.je_hdr_id     = aj.je_header_id
                                                           -- Missing: AND dgj.je_line_num = aj.je_line_num
ORDER BY
    aj.journal_type, aj.ledger_id, prd.period_year, prd.period_num, aj.je_header_id
;

