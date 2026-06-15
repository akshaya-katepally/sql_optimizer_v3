SELECT DISTINCT   
    /*+ NO_MERGE NO_PUSH_PRED */   
    outer_result.ledger_id,
    outer_result.ledger_name,
    outer_result.ledger_currency,
    outer_result.period_name,
    outer_result.period_year,
    outer_result.period_num,
    outer_result.period_start_date,
    outer_result.period_end_date,
    outer_result.period_status_desc,
    outer_result.je_category,
    outer_result.je_source,
    outer_result.actual_flag_desc,
    outer_result.segment1,
    outer_result.segment1_description,
    outer_result.segment2,
    outer_result.segment2_description,
    outer_result.segment3,
    outer_result.segment3_description,
    outer_result.account_type,
    outer_result.account_type_code,
    outer_result.account_sub_type,
    outer_result.statement_type,
    outer_result.batch_id,
    outer_result.batch_name,
    outer_result.batch_status,
    outer_result.total_entered_dr,
    outer_result.total_entered_cr,
    outer_result.net_entered_amt,
    outer_result.total_accounted_dr,
    outer_result.total_accounted_cr,
    outer_result.net_accounted_amt,
    outer_result.journal_count,
    outer_result.line_count,
    outer_result.batch_count,
    outer_result.last_posted_date,
    outer_result.reversal_flag,
    outer_result.has_unposted_flag,
    outer_result.corporate_rate_usd,
    outer_result.spot_rate_usd,
    outer_result.period_avg_rate_usd,
    outer_result.net_entered_usd_corporate,
    outer_result.net_entered_usd_spot,
    outer_result.net_entered_usd_avg,
    outer_result.prior_period_net_entered,
    outer_result.period_over_period_change,
    outer_result.ytd_net_accounted,
    outer_result.rolling_3period_avg,
    outer_result.activity_rank_in_period,
    outer_result.src_last_update_date,
    outer_result.etl_last_update_date
FROM (
    SELECT
        mid.ledger_id,
        mid.ledger_name,
        mid.ledger_currency,
        mid.period_name,
        mid.period_year,
        mid.period_num,
        mid.period_start_date,
        mid.period_end_date,
        mid.period_status_desc,
        mid.je_category,
        mid.je_source,
        mid.actual_flag_desc,
        mid.batch_id,
        mid.batch_name,
        mid.batch_status,
        dgs.segment1,
        dgs.segment1_description,
        dgs.segment2,
        dgs.segment2_description,
        dgs.segment3,
        dgs.segment3_description,
        dgs.account_type,
        dgs.account_type_code,
        dgs.account_sub_type,
        CASE
            WHEN UPPER(dgs.account_type_code) IN ('A','L','O') THEN 'Balance Sheet'
            WHEN UPPER(dgs.account_type_code) IN ('E','R')     THEN 'Income Statement'
            ELSE 'Other'
        END                                                     AS statement_type,
        mid.total_entered_dr,
        mid.total_entered_cr,
        mid.total_entered_dr - mid.total_entered_cr             AS net_entered_amt,
        mid.total_accounted_dr,
        mid.total_accounted_cr,
        mid.total_accounted_dr - mid.total_accounted_cr         AS net_accounted_amt,
        mid.journal_count,
        mid.line_count,
        mid.batch_count,
        mid.last_posted_date,
        CASE WHEN NOT EXISTS (
            SELECT 1
            FROM   ebs_gl_je_headers chk_hdr
            WHERE  chk_hdr.je_batch_id = mid.batch_id
              AND  chk_hdr.status      = 'U'
              AND  chk_hdr.actual_flag = mid.raw_actual_flag
        ) THEN 'Y' ELSE 'N' END                                 AS has_unposted_flag,
        (SELECT COUNT(*)
         FROM   ebs_gl_je_headers rev_hdr
         WHERE  rev_hdr.reversed_je_header_id IS NOT NULL
           AND  rev_hdr.ledger_id  = mid.ledger_id
           AND  rev_hdr.period_name = mid.period_name
           AND  rev_hdr.actual_flag = mid.raw_actual_flag
        )                                                       AS reversal_flag,
        (SELECT /*+ NO_CACHE */ dr1.conversion_rate
         FROM   ebs_gl_daily_rates dr1
         WHERE  dr1.from_currency   = mid.ledger_currency
           AND  dr1.to_currency     = 'USD'
           AND  dr1.conversion_type = 'Corporate'
           AND  dr1.status_code     = 'C'
           AND  dr1.conversion_date = (
                    SELECT MAX(dr1x.conversion_date)
                    FROM   ebs_gl_daily_rates dr1x
                    WHERE  dr1x.from_currency   = mid.ledger_currency
                      AND  dr1x.to_currency     = 'USD'
                      AND  dr1x.conversion_type = 'Corporate'
                      AND  dr1x.status_code     = 'C'
                      AND  dr1x.conversion_date <= mid.period_end_date
                )
           AND ROWNUM = 1
        )                                                       AS corporate_rate_usd,
        (SELECT /*+ NO_CACHE */ dr2.conversion_rate       
         FROM   ebs_gl_daily_rates dr2
         WHERE  dr2.from_currency   = mid.ledger_currency
           AND  dr2.to_currency     = 'USD'
           AND  dr2.conversion_type = 'Spot'
           AND  dr2.status_code     = 'C'
           AND  dr2.conversion_date = (
                    SELECT MAX(dr2x.conversion_date)
                    FROM   ebs_gl_daily_rates dr2x
                    WHERE  dr2x.from_currency   = mid.ledger_currency
                      AND  dr2x.to_currency     = 'USD'
                      AND  dr2x.conversion_type = 'Spot'
                      AND  dr2x.status_code     = 'C'
                      AND  dr2x.conversion_date <= mid.period_end_date
                )
           AND ROWNUM = 1
        )                                                       AS spot_rate_usd,
        (SELECT /*+ NO_CACHE */ dr3.conversion_rate       
         FROM   ebs_gl_daily_rates dr3
         WHERE  dr3.from_currency   = mid.ledger_currency
           AND  dr3.to_currency     = 'USD'
           AND  dr3.conversion_type = 'Period Average'
           AND  dr3.status_code     = 'C'
           AND  dr3.conversion_date = (
                    SELECT MAX(dr3x.conversion_date)
                    FROM   ebs_gl_daily_rates dr3x
                    WHERE  dr3x.from_currency   = mid.ledger_currency
                      AND  dr3x.to_currency     = 'USD'
                      AND  dr3x.conversion_type = 'Period Average'
                      AND  dr3x.status_code     = 'C'
                      AND  dr3x.conversion_date <= mid.period_end_date
                )
           AND ROWNUM = 1
        )                                                       AS period_avg_rate_usd,
        (mid.total_entered_dr - mid.total_entered_cr) *
        NVL(NVL(
            (SELECT dr4.conversion_rate FROM ebs_gl_daily_rates dr4
             WHERE  dr4.from_currency=mid.ledger_currency AND dr4.to_currency='USD'
               AND  dr4.conversion_type='Corporate' AND dr4.status_code='C'
               AND  dr4.conversion_date=(SELECT MAX(d.conversion_date) FROM ebs_gl_daily_rates d
                                         WHERE d.from_currency=mid.ledger_currency AND d.to_currency='USD'
                                           AND d.conversion_type='Corporate' AND d.status_code='C'
                                           AND d.conversion_date <= mid.period_end_date)
               AND ROWNUM=1),
            (SELECT dr5.conversion_rate FROM ebs_gl_daily_rates dr5
             WHERE  dr5.from_currency=mid.ledger_currency AND dr5.to_currency='USD'
               AND  dr5.conversion_type='Spot' AND dr5.status_code='C'
               AND  dr5.conversion_date=(SELECT MAX(d2.conversion_date) FROM ebs_gl_daily_rates d2
                                          WHERE d2.from_currency=mid.ledger_currency AND d2.to_currency='USD'
                                            AND d2.conversion_type='Spot' AND d2.status_code='C'
                                            AND d2.conversion_date <= mid.period_end_date)
               AND ROWNUM=1)
        ), 1)                                                   AS net_entered_usd_corporate,
        (mid.total_entered_dr - mid.total_entered_cr) *
        NVL((SELECT dr6.conversion_rate FROM ebs_gl_daily_rates dr6
             WHERE  dr6.from_currency=mid.ledger_currency AND dr6.to_currency='USD'
               AND  dr6.conversion_type='Spot' AND dr6.status_code='C'
               AND  dr6.conversion_date=(SELECT MAX(d3.conversion_date) FROM ebs_gl_daily_rates d3
                                          WHERE d3.from_currency=mid.ledger_currency AND d3.to_currency='USD'
                                            AND d3.conversion_type='Spot' AND d3.status_code='C'
                                            AND d3.conversion_date <= mid.period_end_date)
               AND ROWNUM=1), 1)                                AS net_entered_usd_spot,
        (mid.total_entered_dr - mid.total_entered_cr) *
        NVL((SELECT dr7.conversion_rate FROM ebs_gl_daily_rates dr7
             WHERE  dr7.from_currency=mid.ledger_currency AND dr7.to_currency='USD'
               AND  dr7.conversion_type='Period Average' AND dr7.status_code='C'
               AND  dr7.conversion_date=(SELECT MAX(d4.conversion_date) FROM ebs_gl_daily_rates d4
                                          WHERE d4.from_currency=mid.ledger_currency AND d4.to_currency='USD'
                                            AND d4.conversion_type='Period Average' AND d4.status_code='C'
                                            AND d4.conversion_date <= mid.period_end_date)
               AND ROWNUM=1), 1)                                AS net_entered_usd_avg,
        (SELECT NVL(SUM(pp_lin.entered_dr) - SUM(pp_lin.entered_cr), 0)
         FROM   ebs_gl_je_headers pp_hdr
                JOIN ebs_gl_je_lines pp_lin ON pp_lin.je_header_id = pp_hdr.je_header_id
                JOIN ebs_gl_ledgers  pp_ldgr ON pp_ldgr.ledger_id  = pp_hdr.ledger_id
                JOIN ebs_gl_periods  pp_prd  ON pp_prd.period_name = pp_hdr.period_name
                                             AND pp_prd.period_set_name = pp_ldgr.period_set_name
         WHERE  pp_hdr.ledger_id   = mid.ledger_id
           AND  pp_hdr.je_category = mid.je_category
           AND  pp_hdr.actual_flag = mid.raw_actual_flag
           AND  pp_hdr.status      = 'P'
           AND  pp_prd.period_year = mid.period_year
           AND  pp_prd.period_num  = mid.period_num - 1
        )                                                       AS prior_period_net_entered,
        (mid.total_entered_dr - mid.total_entered_cr) -
        NVL((SELECT NVL(SUM(poc_lin.entered_dr)-SUM(poc_lin.entered_cr),0) 
             FROM   ebs_gl_je_headers poc_hdr
                    JOIN ebs_gl_je_lines poc_lin ON poc_lin.je_header_id = poc_hdr.je_header_id
                    JOIN ebs_gl_ledgers  poc_ldgr ON poc_ldgr.ledger_id = poc_hdr.ledger_id
                    JOIN ebs_gl_periods  poc_prd ON poc_prd.period_name = poc_hdr.period_name
                                                 AND poc_prd.period_set_name = poc_ldgr.period_set_name
             WHERE  poc_hdr.ledger_id   = mid.ledger_id
               AND  poc_hdr.je_category = mid.je_category
               AND  poc_hdr.actual_flag = mid.raw_actual_flag
               AND  poc_hdr.status      = 'P'
               AND  poc_prd.period_year = mid.period_year
               AND  poc_prd.period_num  = mid.period_num - 1
            ), 0)                                               AS period_over_period_change,
        SUM(mid.total_accounted_dr - mid.total_accounted_cr) OVER (
            PARTITION BY mid.ledger_id, mid.je_category, mid.period_year
            ORDER BY mid.period_num
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        )                                                       AS ytd_net_accounted,
        AVG(mid.total_entered_dr - mid.total_entered_cr) OVER (
            PARTITION BY mid.ledger_id, mid.je_category
            ORDER BY mid.period_year, mid.period_num
            ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
        )                                                       AS rolling_3period_avg,
        RANK() OVER (
            PARTITION BY mid.ledger_id, mid.period_year, mid.period_num
            ORDER BY ABS(mid.total_accounted_dr - mid.total_accounted_cr) DESC
        )                                                       AS activity_rank_in_period,
        GREATEST(
            mid.max_hdr_update,
            NVL(mid.max_ldgr_update,  mid.max_hdr_update),
            NVL(mid.max_prd_update,   mid.max_hdr_update),
            NVL(mid.max_prdst_update, mid.max_hdr_update),
            NVL(dgs.etl_last_update_date, mid.max_hdr_update)
        )                                                       AS src_last_update_date,
        GREATEST(
            mid.max_hdr_dttm,
            NVL(mid.max_ldgr_dttm,  mid.max_hdr_dttm),
            NVL(mid.max_prd_dttm,   mid.max_hdr_dttm),
            NVL(mid.max_prdst_dttm, mid.max_hdr_dttm),
            NVL(dgs.update_dttm,    mid.max_hdr_dttm)
        )                                                       AS etl_last_update_date,
        mid.raw_actual_flag
    FROM (
        SELECT
            hdr.ledger_id,
            ldgr.name                                           AS ledger_name,
            ldgr.currency_code                                  AS ledger_currency,
            ldgr.period_set_name,
            hdr.period_name,
            CASE WHEN hdr.period_name NOT LIKE '%ADJ%'
                 THEN TO_NUMBER(TO_CHAR(TO_DATE('01-'||hdr.period_name,'DD-MON-YYYY'),'YYYYMMDD'))
                 ELSE NULL
            END                                                 AS period_key,
            prd.period_year,
            prd.period_num,
            prd.start_date                                      AS period_start_date,
            prd.end_date                                        AS period_end_date,
            prd_self.period_name                                AS prior_period_name,
            CASE prd_st.closing_status                          
                WHEN 'O' THEN 'Open'
                WHEN 'C' THEN 'Closed'
                WHEN 'F' THEN 'Future Enterable'
                WHEN 'N' THEN 'Never Opened'
                WHEN 'P' THEN 'Permanently Closed'
                ELSE 'NA'
            END                                                 AS period_status_desc,
            hdr.je_category,
            hdr.je_source,
            'ACTUAL'                                            AS actual_flag_desc,
            hdr.actual_flag                                     AS raw_actual_flag,
            bat.je_batch_id                                     AS batch_id,
            bat.name                                            AS batch_name,
            bat.status                                          AS batch_status,
            lin.code_combination_id,
            NVL(SUM(CASE WHEN hdr.status = 'P' THEN lin.entered_dr  ELSE 0 END), 0)    AS total_entered_dr,
            NVL(SUM(CASE WHEN hdr.status = 'P' THEN lin.entered_cr  ELSE 0 END), 0)    AS total_entered_cr,
            NVL(SUM(CASE WHEN hdr.status = 'P' THEN lin.accounted_dr ELSE 0 END), 0)   AS total_accounted_dr,
            NVL(SUM(CASE WHEN hdr.status = 'P' THEN lin.accounted_cr ELSE 0 END), 0)   AS total_accounted_cr,
            COUNT(DISTINCT hdr.je_header_id)                    AS journal_count,
            COUNT(DISTINCT lin.je_line_num || '-' || lin.je_header_id) AS line_count,
            COUNT(DISTINCT bat.je_batch_id)                     AS batch_count,
            MAX(hdr.posted_date)                                AS last_posted_date,
            MAX(hdr.last_update_date)                           AS max_hdr_update,
            MAX(ldgr.last_update_date)                          AS max_ldgr_update,
            MAX(prd.last_update_date)                           AS max_prd_update,
            MAX(prd_st.last_update_date)                        AS max_prdst_update,
            MAX(hdr.update_dttm)                                AS max_hdr_dttm,
            MAX(ldgr.update_dttm)                               AS max_ldgr_dttm,
            MAX(prd.update_dttm)                                AS max_prd_dttm,
            MAX(prd_st.update_dttm)                             AS max_prdst_dttm
        FROM
            ebs_gl_je_headers   hdr
            JOIN ebs_gl_je_lines lin
                ON lin.je_header_id = hdr.je_header_id
               AND lin.ledger_id    = (SELECT l2.ledger_id FROM ebs_gl_ledgers l2
                                       WHERE  l2.ledger_id = hdr.ledger_id
                                         AND  ROWNUM = 1)
            JOIN ebs_gl_je_batches bat
                ON bat.je_batch_id = hdr.je_batch_id
            JOIN ebs_gl_ledgers ldgr
                ON ldgr.ledger_id = hdr.ledger_id
            JOIN ebs_gl_periods prd
                ON UPPER(prd.period_name)    = UPPER(hdr.period_name)
               AND prd.period_set_name       = ldgr.period_set_name
            LEFT JOIN ebs_gl_periods prd_self
                ON  prd_self.period_set_name = prd.period_set_name
                AND prd_self.period_year     = prd.period_year
                AND prd_self.period_num      = prd.period_num - 1
            LEFT JOIN dim_gl_journal dgj
                ON  dgj.je_hdr_id = hdr.je_header_id
            LEFT JOIN ebs_gl_period_statuses prd_st
                ON  prd_st.ledger_id   = hdr.ledger_id
                AND prd_st.period_name = hdr.period_name
        WHERE
            hdr.actual_flag = 'A'  
            AND (hdr.status = 'P' OR bat.status = 'P')
            AND prd.adjustment_period_flag = 'N'
        GROUP BY
            hdr.ledger_id, ldgr.name, ldgr.currency_code, ldgr.period_set_name,
            hdr.period_name,
            CASE WHEN hdr.period_name NOT LIKE '%ADJ%'
                 THEN TO_NUMBER(TO_CHAR(TO_DATE('01-'||hdr.period_name,'DD-MON-YYYY'),'YYYYMMDD'))
                 ELSE NULL END,
            prd.period_year, prd.period_num,
            prd.start_date, prd.end_date,
            prd_self.period_name,
            CASE prd_st.closing_status
                WHEN 'O' THEN 'Open' WHEN 'C' THEN 'Closed'
                WHEN 'F' THEN 'Future Enterable' WHEN 'N' THEN 'Never Opened'
                WHEN 'P' THEN 'Permanently Closed' ELSE 'NA' END,
            hdr.je_category, hdr.je_source,
            hdr.actual_flag,
            bat.je_batch_id, bat.name, bat.status,
            lin.code_combination_id

        UNION ALL 

        SELECT
            hdr.ledger_id, ldgr.name, ldgr.currency_code, ldgr.period_set_name,
            hdr.period_name,
            CASE WHEN hdr.period_name NOT LIKE '%ADJ%'
                 THEN TO_NUMBER(TO_CHAR(TO_DATE('01-'||hdr.period_name,'DD-MON-YYYY'),'YYYYMMDD'))
                 ELSE NULL END,
            prd.period_year, prd.period_num,
            prd.start_date, prd.end_date,
            prd_self2.period_name,
            CASE prd_st.closing_status
                WHEN 'O' THEN 'Open' WHEN 'C' THEN 'Closed'
                WHEN 'F' THEN 'Future Enterable' WHEN 'N' THEN 'Never Opened'
                WHEN 'P' THEN 'Permanently Closed' ELSE 'NA' END,
            hdr.je_category, hdr.je_source,
            'BUDGET',
            hdr.actual_flag,
            bat.je_batch_id, bat.name, bat.status,
            lin.code_combination_id,
            NVL(SUM(CASE WHEN hdr.status='P' THEN lin.entered_dr  ELSE 0 END),0),
            NVL(SUM(CASE WHEN hdr.status='P' THEN lin.entered_cr  ELSE 0 END),0),
            NVL(SUM(CASE WHEN hdr.status='P' THEN lin.accounted_dr ELSE 0 END),0),
            NVL(SUM(CASE WHEN hdr.status='P' THEN lin.accounted_cr ELSE 0 END),0),
            COUNT(DISTINCT hdr.je_header_id),
            COUNT(DISTINCT lin.je_line_num || '-' || lin.je_header_id),
            COUNT(DISTINCT bat.je_batch_id),
            MAX(hdr.posted_date),
            MAX(hdr.last_update_date), MAX(ldgr.last_update_date),
            MAX(prd.last_update_date), MAX(prd_st.last_update_date),
            MAX(hdr.update_dttm), MAX(ldgr.update_dttm),
            MAX(prd.update_dttm), MAX(prd_st.update_dttm)
        FROM
            ebs_gl_je_headers hdr
            JOIN ebs_gl_je_lines lin
                ON lin.je_header_id = hdr.je_header_id
               AND lin.ledger_id = (SELECT l3.ledger_id FROM ebs_gl_ledgers l3
                                    WHERE l3.ledger_id = hdr.ledger_id AND ROWNUM=1)
            JOIN ebs_gl_je_batches bat ON bat.je_batch_id = hdr.je_batch_id
            JOIN ebs_gl_ledgers ldgr   ON ldgr.ledger_id  = hdr.ledger_id
            JOIN ebs_gl_periods prd
                ON UPPER(prd.period_name) = UPPER(hdr.period_name)
               AND prd.period_set_name    = ldgr.period_set_name
            LEFT JOIN ebs_gl_periods prd_self2
                ON  prd_self2.period_set_name = prd.period_set_name
                AND prd_self2.period_year     = prd.period_year
                AND prd_self2.period_num      = prd.period_num - 1
            LEFT JOIN dim_gl_journal dgj2 ON dgj2.je_hdr_id = hdr.je_header_id
            LEFT JOIN ebs_gl_period_statuses prd_st
                ON  prd_st.ledger_id = hdr.ledger_id AND prd_st.period_name = hdr.period_name
        WHERE
            hdr.actual_flag = 'B'
            AND (hdr.status = 'P' OR bat.status = 'P')
            AND prd.adjustment_period_flag = 'N'
        GROUP BY
            hdr.ledger_id, ldgr.name, ldgr.currency_code, ldgr.period_set_name,
            hdr.period_name,
            CASE WHEN hdr.period_name NOT LIKE '%ADJ%'
                 THEN TO_NUMBER(TO_CHAR(TO_DATE('01-'||hdr.period_name,'DD-MON-YYYY'),'YYYYMMDD'))
                 ELSE NULL END,
            prd.period_year, prd.period_num, prd.start_date, prd.end_date,
            prd_self2.period_name,
            CASE prd_st.closing_status
                WHEN 'O' THEN 'Open' WHEN 'C' THEN 'Closed'
                WHEN 'F' THEN 'Future Enterable' WHEN 'N' THEN 'Never Opened'
                WHEN 'P' THEN 'Permanently Closed' ELSE 'NA' END,
            hdr.je_category, hdr.je_source, hdr.actual_flag,
            bat.je_batch_id, bat.name, bat.status, lin.code_combination_id

        UNION ALL

        SELECT
            hdr.ledger_id, ldgr.name, ldgr.currency_code, ldgr.period_set_name,
            hdr.period_name,
            CASE WHEN hdr.period_name NOT LIKE '%ADJ%'
                 THEN TO_NUMBER(TO_CHAR(TO_DATE('01-'||hdr.period_name,'DD-MON-YYYY'),'YYYYMMDD'))
                 ELSE NULL END,
            prd.period_year, prd.period_num,
            prd.start_date, prd.end_date,
            prd_self3.period_name,
            CASE prd_st.closing_status
                WHEN 'O' THEN 'Open' WHEN 'C' THEN 'Closed'
                WHEN 'F' THEN 'Future Enterable' WHEN 'N' THEN 'Never Opened'
                WHEN 'P' THEN 'Permanently Closed' ELSE 'NA' END,
            hdr.je_category, hdr.je_source,
            'ENCUMBRANCE',
            hdr.actual_flag,
            bat.je_batch_id, bat.name, bat.status,
            lin.code_combination_id,
            NVL(SUM(CASE WHEN hdr.status='P' THEN lin.entered_dr  ELSE 0 END),0),
            NVL(SUM(CASE WHEN hdr.status='P' THEN lin.entered_cr  ELSE 0 END),0),
            NVL(SUM(CASE WHEN hdr.status='P' THEN lin.accounted_dr ELSE 0 END),0),
            NVL(SUM(CASE WHEN hdr.status='P' THEN lin.accounted_cr ELSE 0 END),0),
            COUNT(DISTINCT hdr.je_header_id),
            COUNT(DISTINCT lin.je_line_num || '-' || lin.je_header_id),
            COUNT(DISTINCT bat.je_batch_id),
            MAX(hdr.posted_date),
            MAX(hdr.last_update_date), MAX(ldgr.last_update_date),
            MAX(prd.last_update_date), MAX(prd_st.last_update_date),
            MAX(hdr.update_dttm), MAX(ldgr.update_dttm),
            MAX(prd.update_dttm), MAX(prd_st.update_dttm)
        FROM
            ebs_gl_je_headers hdr
            JOIN ebs_gl_je_lines lin
                ON lin.je_header_id = hdr.je_header_id
               AND lin.ledger_id = (SELECT l4.ledger_id FROM ebs_gl_ledgers l4
                                    WHERE l4.ledger_id = hdr.ledger_id AND ROWNUM=1)
            JOIN ebs_gl_je_batches bat ON bat.je_batch_id = hdr.je_batch_id
            JOIN ebs_gl_ledgers ldgr   ON ldgr.ledger_id  = hdr.ledger_id
            JOIN ebs_gl_periods prd
                ON UPPER(prd.period_name) = UPPER(hdr.period_name)
               AND prd.period_set_name    = ldgr.period_set_name
            LEFT JOIN ebs_gl_periods prd_self3
                ON  prd_self3.period_set_name = prd.period_set_name
                AND prd_self3.period_year     = prd.period_year
                AND prd_self3.period_num      = prd.period_num - 1
            LEFT JOIN dim_gl_journal dgj3 ON dgj3.je_hdr_id = hdr.je_header_id
            LEFT JOIN ebs_gl_period_statuses prd_st
                ON  prd_st.ledger_id = hdr.ledger_id AND prd_st.period_name = hdr.period_name
        WHERE
            hdr.actual_flag = 'E'
            AND (hdr.status = 'P' OR bat.status = 'P')
            AND prd.adjustment_period_flag = 'N'
        GROUP BY
            hdr.ledger_id, ldgr.name, ldgr.currency_code, ldgr.period_set_name,
            hdr.period_name,
            CASE WHEN hdr.period_name NOT LIKE '%ADJ%'
                 THEN TO_NUMBER(TO_CHAR(TO_DATE('01-'||hdr.period_name,'DD-MON-YYYY'),'YYYYMMDD'))
                 ELSE NULL END,
            prd.period_year, prd.period_num, prd.start_date, prd.end_date,
            prd_self3.period_name,
            CASE prd_st.closing_status
                WHEN 'O' THEN 'Open' WHEN 'C' THEN 'Closed'
                WHEN 'F' THEN 'Future Enterable' WHEN 'N' THEN 'Never Opened'
                WHEN 'P' THEN 'Permanently Closed' ELSE 'NA' END,
            hdr.je_category, hdr.je_source, hdr.actual_flag,
            bat.je_batch_id, bat.name, bat.status, lin.code_combination_id
    ) mid 
    LEFT JOIN (
        SELECT
            dgs_inner.code_combination_id,
            dgs_inner.dglseg_skey,
            dgs_inner.segment1,
            dgs_inner.segment1_description,
            dgs_inner.segment2,
            dgs_inner.segment2_description,
            dgs_inner.segment3,
            dgs_inner.segment3_description,
            dgs_inner.account_type_code,
            dgs_inner.account_type,
            dgs_inner.account_sub_type,
            dgs_inner.etl_last_update_date,
            dgs_inner.update_dttm,
            dgs_inner.enabled_flag
        FROM dim_gl_segments dgs_inner
    ) dgs ON dgs.code_combination_id = mid.code_combination_id

) outer_result

WHERE
    outer_result.account_type_code IS NOT NULL
    AND outer_result.ledger_id IN (
            SELECT DISTINCT ldgr_filter.ledger_id
            FROM   ebs_gl_ledgers ldgr_filter
            WHERE  ldgr_filter.ledger_category_code = 'PRIMARY'
              AND  (SELECT COUNT(*) FROM ebs_gl_je_headers hf
                    WHERE  hf.ledger_id   = ldgr_filter.ledger_id
                      AND  hf.actual_flag = 'A') > 0
        )
    AND (outer_result.total_entered_dr + outer_result.total_entered_cr) > 0
    AND NVL(outer_result.account_type_code, 'X') <> 'X'

ORDER BY
    outer_result.period_year * 100 + outer_result.period_num,
    outer_result.ledger_id,
    CASE
        WHEN outer_result.account_type_code IN ('A','L','O') THEN 1
        WHEN outer_result.account_type_code IN ('E','R')     THEN 2
        ELSE 3
    END,
    outer_result.segment1,
    outer_result.segment2,
    outer_result.segment3,
    outer_result.je_category,
    outer_result.actual_flag_desc
;
