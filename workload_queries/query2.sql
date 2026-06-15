SELECT
    NVL(dgs.dglseg_skey, -1)                                AS dglseg_skey,
    NVL(dgj.dglj_skey, -1)                                  AS dglj_skey,
    hdr.je_header_id,
    hdr.name                                                 AS journal_name,
    hdr.je_category,
    hdr.je_source,
    hdr.ledger_id,
    ldgr.name                                                AS ledger_name,
    ldgr.currency_code                                       AS ledger_currency,
    hdr.currency_code                                        AS journal_currency,
    hdr.period_name,
    CASE prd_st.closing_status
        WHEN 'O' THEN 'Open'
        WHEN 'C' THEN 'Closed'
        WHEN 'F' THEN 'Future Enterable'
        WHEN 'N' THEN 'Never Opened'
        WHEN 'P' THEN 'Permanently Closed'
        ELSE 'NA'
    END                                                      AS period_status,
    CASE
        WHEN hdr.period_name NOT LIKE '%ADJ%'
        THEN TO_NUMBER(TO_CHAR(TO_DATE('01-' || hdr.period_name), 'YYYYMMDD'))
        ELSE NULL
    END                                                      AS period_key,
    prd.period_year,
    prd.period_num,
    prd.start_date                                           AS period_start_date,
    prd.end_date                                             AS period_end_date,
    dgs.segment1                                             AS company,
    dgs.segment2                                             AS cost_center,
    dgs.segment3                                             AS account,
    dgs.account_type,
    dgs.account_type_code,
    -- Aggregated line amounts in entered currency
    NVL(SUM(lin.entered_dr),  0)                             AS total_entered_dr,
    NVL(SUM(lin.entered_cr),  0)                             AS total_entered_cr,
    NVL(SUM(lin.entered_dr),  0) - NVL(SUM(lin.entered_cr), 0) AS net_entered_amt,
    -- Aggregated line amounts in accounted (ledger) currency
    NVL(SUM(lin.accounted_dr), 0)                            AS total_accounted_dr,
    NVL(SUM(lin.accounted_cr), 0)                            AS total_accounted_cr,
    NVL(SUM(lin.accounted_dr), 0) - NVL(SUM(lin.accounted_cr), 0) AS net_accounted_amt,
    -- Converted to USD using a scalar subquery per row — optimization target
    NVL(SUM(lin.accounted_dr), 0) *
        (SELECT dr.conversion_rate
         FROM   ebs_gl_daily_rates dr
         WHERE  dr.from_currency  = ldgr.currency_code
           AND  dr.to_currency    = 'USD'
           AND  dr.conversion_type = 'Corporate'
           AND  dr.conversion_date = (
                    SELECT MAX(dr2.conversion_date)
                    FROM   ebs_gl_daily_rates dr2
                    WHERE  dr2.from_currency  = ldgr.currency_code
                      AND  dr2.to_currency    = 'USD'
                      AND  dr2.conversion_type = 'Corporate'
                      AND  dr2.conversion_date <= prd.end_date
                )
         AND ROWNUM = 1)                                     AS total_dr_usd,
    GREATEST(
        hdr.last_update_date,
        NVL(ldgr.last_update_date,  hdr.last_update_date),
        NVL(prd.last_update_date,   hdr.last_update_date),
        NVL(dgs.etl_last_update_date, hdr.last_update_date),
        NVL(prd_st.last_update_date, hdr.last_update_date)
    )                                                        AS src_last_update_date,
    GREATEST(
        hdr.update_dttm,
        NVL(ldgr.update_dttm,  hdr.update_dttm),
        NVL(prd.update_dttm,   hdr.update_dttm),
        NVL(dgs.update_dttm,   hdr.update_dttm),
        NVL(prd_st.update_dttm, hdr.update_dttm)
    )                                                        AS etl_last_update_date
FROM
    ebs_gl_je_headers     hdr
    JOIN ebs_gl_je_lines  lin     ON  lin.je_header_id  = hdr.je_header_id
    LEFT JOIN ebs_gl_ledgers ldgr ON  ldgr.ledger_id    = hdr.ledger_id
    LEFT JOIN ebs_gl_periods prd  ON  prd.period_name   = hdr.period_name
                                  AND prd.period_set_name = ldgr.period_set_name
    LEFT JOIN dim_gl_segments dgs ON  dgs.code_combination_id = lin.code_combination_id
    LEFT JOIN dim_gl_journal  dgj ON  dgj.je_hdr_id     = hdr.je_header_id
                                  AND dgj.je_line_num    = lin.je_line_num
    LEFT JOIN ebs_gl_period_statuses prd_st
                                  ON  prd_st.application_id  = 101
                                  AND prd_st.ledger_id        = hdr.ledger_id
                                  AND prd_st.period_name      = hdr.period_name
WHERE
    hdr.actual_flag    = 'A'
    AND hdr.status     = 'P'
    AND ldgr.ledger_category_code = 'PRIMARY'
GROUP BY
    NVL(dgs.dglseg_skey, -1),
    NVL(dgj.dglj_skey, -1),
    hdr.je_header_id,
    hdr.name,
    hdr.je_category,
    hdr.je_source,
    hdr.ledger_id,
    ldgr.name,
    ldgr.currency_code,
    hdr.currency_code,
    hdr.period_name,
    CASE prd_st.closing_status
        WHEN 'O' THEN 'Open'  WHEN 'C' THEN 'Closed'
        WHEN 'F' THEN 'Future Enterable' WHEN 'N' THEN 'Never Opened'
        WHEN 'P' THEN 'Permanently Closed' ELSE 'NA'
    END,
    CASE WHEN hdr.period_name NOT LIKE '%ADJ%'
         THEN TO_NUMBER(TO_CHAR(TO_DATE('01-' || hdr.period_name), 'YYYYMMDD'))
         ELSE NULL END,
    prd.period_year, prd.period_num,
    prd.start_date, prd.end_date,
    dgs.segment1, dgs.segment2, dgs.segment3,
    dgs.account_type, dgs.account_type_code,
    GREATEST(hdr.last_update_date, NVL(ldgr.last_update_date,hdr.last_update_date),
             NVL(prd.last_update_date,hdr.last_update_date),
             NVL(dgs.etl_last_update_date,hdr.last_update_date),
             NVL(prd_st.last_update_date,hdr.last_update_date)),
    GREATEST(hdr.update_dttm, NVL(ldgr.update_dttm,hdr.update_dttm),
             NVL(prd.update_dttm,hdr.update_dttm), NVL(dgs.update_dttm,hdr.update_dttm),
             NVL(prd_st.update_dttm,hdr.update_dttm))
;
