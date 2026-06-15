WITH segment_activity AS (
    SELECT
        dgs.segment1,
        dgs.segment1_description                            AS company_name,
        dgs.segment2,
        dgs.segment2_description                            AS cost_center_name,
        dgs.segment3                                        AS account_code,
        dgs.segment3_description                            AS account_name,
        dgs.account_type_code,
        dgs.account_type,
        dgs.account_sub_type,
        prd.period_year,
        prd.period_num,
        prd.start_date,
        prd.end_date,
        prd.period_name,
        ldgr.ledger_id,
        ldgr.name                                           AS ledger_name,
        ldgr.currency_code,
        lin.code_combination_id,
        -- OR in WHERE prevents index use on status columns
        DECODE(hdr.actual_flag, 'A', 'Actual', 'B', 'Budget', 'Encumbrance') AS flag_desc,
        NVL(SUM(lin.entered_dr),  0)                        AS period_dr,
        NVL(SUM(lin.entered_cr),  0)                        AS period_cr,
        NVL(SUM(lin.accounted_dr),0)                        AS period_acc_dr,
        NVL(SUM(lin.accounted_cr),0)                        AS period_acc_cr,
        COUNT(DISTINCT hdr.je_header_id)                    AS journal_count,
        COUNT(DISTINCT bat.je_batch_id)                     AS batch_count,
        MAX(hdr.posted_date)                                AS last_posted_date
    FROM
        ebs_gl_je_lines      lin
        JOIN ebs_gl_je_headers hdr ON hdr.je_header_id  = lin.je_header_id
        JOIN ebs_gl_je_batches bat ON bat.je_batch_id   = hdr.je_batch_id
        JOIN ebs_gl_ledgers  ldgr  ON ldgr.ledger_id    = hdr.ledger_id
        JOIN ebs_gl_periods  prd   ON prd.period_name   = hdr.period_name
                                   AND prd.period_set_name = ldgr.period_set_name
        JOIN dim_gl_segments dgs   ON dgs.code_combination_id = lin.code_combination_id
    WHERE
        (hdr.status = 'P' OR bat.status = 'P')              -- OR inhibits index
        AND prd.adjustment_period_flag = 'N'
        AND dgs.enabled_flag = 'Y'
    GROUP BY
        dgs.segment1, dgs.segment1_description,
        dgs.segment2, dgs.segment2_description,
        dgs.segment3, dgs.segment3_description,
        dgs.account_type_code, dgs.account_type, dgs.account_sub_type,
        prd.period_year, prd.period_num, prd.start_date, prd.end_date, prd.period_name,
        ldgr.ledger_id, ldgr.name, ldgr.currency_code,
        lin.code_combination_id,
        DECODE(hdr.actual_flag,'A','Actual','B','Budget','Encumbrance')
)
SELECT
    sa.segment1,
    sa.company_name,
    sa.segment2,
    sa.cost_center_name,
    sa.account_code,
    sa.account_name,
    sa.account_type,
    sa.account_sub_type,
    sa.ledger_id,
    sa.ledger_name,
    sa.currency_code,
    sa.period_year,
    sa.period_num,
    sa.period_name,
    sa.start_date,
    sa.end_date,
    sa.flag_desc,
    sa.period_dr,
    sa.period_cr,
    sa.period_dr - sa.period_cr                             AS net_period_amt,
    sa.period_acc_dr,
    sa.period_acc_cr,
    sa.journal_count,
    sa.batch_count,
    sa.last_posted_date,
    -- Multiple OVER clauses with different PARTITION BY = multiple hidden sorts
    SUM(sa.period_dr - sa.period_cr) OVER (
        PARTITION BY sa.ledger_id, sa.segment1, sa.segment2, sa.account_code, sa.period_year
        ORDER BY sa.period_num
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    )                                                        AS ytd_net_amt,
    SUM(sa.period_dr - sa.period_cr) OVER (
        PARTITION BY sa.ledger_id, sa.segment1, sa.account_code
        ORDER BY sa.period_year, sa.period_num
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    )                                                        AS inception_to_date_amt,
    AVG(sa.period_dr - sa.period_cr) OVER (
        PARTITION BY sa.ledger_id, sa.segment2, sa.period_year
        ORDER BY sa.period_num
        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    )                                                        AS rolling_3period_avg,
    RANK() OVER (
        PARTITION BY sa.ledger_id, sa.period_year, sa.period_num
        ORDER BY ABS(sa.period_dr - sa.period_cr) DESC
    )                                                        AS activity_rank
FROM
    segment_activity sa
ORDER BY
    sa.ledger_id, sa.period_year, sa.period_num,
    sa.segment1, sa.segment2, sa.account_code
;

