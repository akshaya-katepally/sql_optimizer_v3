WITH batch_totals AS (
    SELECT
        bat.je_batch_id,
        bat.name                                        AS batch_name,
        bat.status                                      AS batch_status,
        bat.actual_flag,
        bat.posted_date,
        bat.default_period_name,
        bat.org_id,
        ldgr.ledger_id,
        ldgr.name                                       AS ledger_name,
        ldgr.currency_code,
        ldgr.period_set_name,
        SUM(bat.running_total_dr)                       AS batch_total_dr,
        SUM(bat.running_total_cr)                       AS batch_total_cr,
        SUM(bat.running_total_accounted_dr)             AS batch_total_acc_dr,
        SUM(bat.running_total_accounted_cr)             AS batch_total_acc_cr,
        COUNT(DISTINCT hdr.je_header_id)                AS header_count,
        SUM(NVL(lin.entered_dr, 0) - NVL(lin.entered_cr, 0)) AS net_entered,
        SUM(NVL(lin.accounted_dr,0) - NVL(lin.accounted_cr,0)) AS net_accounted
    FROM
        ebs_gl_je_batches    bat
        JOIN ebs_gl_je_headers hdr ON hdr.je_batch_id = bat.je_batch_id
        JOIN ebs_gl_je_lines   lin ON lin.je_header_id = hdr.je_header_id
        LEFT JOIN ebs_gl_ledgers ldgr ON ldgr.ledger_id = hdr.ledger_id
    WHERE
        bat.actual_flag = 'A'
        AND bat.status  = 'P'
    GROUP BY
        bat.je_batch_id, bat.name, bat.status, bat.actual_flag,
        bat.posted_date, bat.default_period_name, bat.org_id,
        ldgr.ledger_id, ldgr.name, ldgr.currency_code, ldgr.period_set_name
),
period_info AS (
    SELECT
        prd.period_name,
        prd.period_set_name,
        prd.period_year,
        prd.period_num,
        prd.start_date,
        prd.end_date,
        prd_st.closing_status,
        prd_st.ledger_id
    FROM
        ebs_gl_periods          prd
        JOIN ebs_gl_period_statuses prd_st
            ON  prd_st.period_name    = prd.period_name
            AND prd_st.application_id = 101
    WHERE prd.adjustment_period_flag = 'N'
),
-- Prior period: separate full subquery — optimization target (single-scan candidate)
prior_period_batch AS (
    SELECT
        hdr.je_batch_id,
        SUM(NVL(lin.entered_dr,0) - NVL(lin.entered_cr,0)) AS prior_net_entered,
        prd2.period_year                                  AS prior_year,
        prd2.period_num                                   AS prior_period_num
    FROM
        ebs_gl_je_headers hdr
        JOIN ebs_gl_je_lines lin ON lin.je_header_id = hdr.je_header_id
        JOIN ebs_gl_ledgers  ldgr2 ON ldgr2.ledger_id = hdr.ledger_id
        JOIN ebs_gl_periods  prd2
            ON prd2.period_name     = hdr.period_name
           AND prd2.period_set_name = ldgr2.period_set_name
    WHERE
        hdr.actual_flag = 'A'
        AND hdr.status  = 'P'
        AND prd2.period_num < (SELECT MAX(p3.period_num) FROM ebs_gl_periods p3
                                WHERE p3.period_set_name = ldgr2.period_set_name
                                  AND p3.period_year = prd2.period_year)
    GROUP BY
        hdr.je_batch_id, prd2.period_year, prd2.period_num
)
SELECT
    bt.je_batch_id,
    bt.batch_name,
    bt.batch_status,
    bt.ledger_id,
    bt.ledger_name,
    bt.currency_code,
    pi.period_year,
    pi.period_num,
    pi.start_date,
    pi.end_date,
    CASE pi.closing_status
        WHEN 'O' THEN 'Open'   WHEN 'C' THEN 'Closed'
        WHEN 'F' THEN 'Future Enterable'
        WHEN 'P' THEN 'Permanently Closed' ELSE 'NA'
    END                                                      AS period_status,
    bt.header_count,
    bt.net_entered,
    bt.net_accounted,
    ppb.prior_net_entered,
    bt.net_entered - NVL(ppb.prior_net_entered, 0)          AS period_over_period_variance,
    ROUND(
        CASE WHEN NVL(ppb.prior_net_entered,0) = 0 THEN NULL
             ELSE (bt.net_entered - ppb.prior_net_entered) / ABS(ppb.prior_net_entered) * 100
        END, 2)                                              AS variance_pct,
    -- LAG after GROUP BY forces extra sort
    LAG(bt.net_entered) OVER (
        PARTITION BY bt.ledger_id
        ORDER BY pi.period_year, pi.period_num
    )                                                        AS prev_batch_net,
    -- NOT EXISTS correlated anti-join — evaluated per row
    CASE WHEN NOT EXISTS (
            SELECT 1 FROM ebs_gl_je_headers hdr2
            WHERE  hdr2.je_batch_id = bt.je_batch_id
              AND  hdr2.status = 'U'
         ) THEN 'Y' ELSE 'N'
    END                                                      AS fully_posted_flag
FROM
    batch_totals             bt
    LEFT JOIN period_info    pi  ON  pi.period_name    = bt.default_period_name
                                 AND pi.period_set_name = bt.period_set_name
                                 AND pi.ledger_id       = bt.ledger_id
    LEFT JOIN prior_period_batch ppb ON ppb.je_batch_id = bt.je_batch_id
ORDER BY
    bt.ledger_id, pi.period_year, pi.period_num, bt.je_batch_id
;
