SELECT
        nvl(dglseg_skey, - 1)                                       AS dglseg_skey,  
        nvl(DGSL_SKEY,-1) AS DGSL_SKEY,
     --NVL(DOG.DOU_SKEY,-1) AS DOU_SKEY,
        gl_bal.code_combination_id                                  AS code_combination_id,
        gl_ldgr.ledger_id,
        gl_ldgr.name                                                AS ledger_name,
        gl_bal.encumbrance_type_id,
        gl_bal.currency_code                                        AS currency_code,
        gl_bal.period_name                                          AS gl_period,
        CASE  CLOSING_STATUS WHEN 'O' THEN 'Open'
               WHEN 'C' THEN 'Closed'
               WHEN 'F' THEN 'Future Enterable'
               WHEN 'N' THEN 'Never Opened'
               WHEN 'P' THEN 'Permanently Closed'
              ELSE 'NA' 
        END GL_PERIOD_STATUS,
        nvl(translated_flag, 'Y')                                   AS translated_flag,
        CASE
            WHEN gl_bal.period_name NOT LIKE '%ADJ%' THEN
                TO_NUMBER(to_char(TO_DATE('01-' || gl_bal.period_name),
                                  'YYYYMMDD'))
            ELSE
                NULL
        END                                                         AS gl_period_key,
        DGSL.TARGET_LEDGER_ID                 ,
DGSL.TARGET_LEDGER_NAME               ,
DGSL.TARGET_LEDGER_SHORT_NAME         ,
DGSL.TARGET_LEDGER_DESCRIPTION        ,
DGSL.TARGET_LEDGER_CATEGORY_CODE      ,
DGSL.TARGET_CHART_OF_ACCOUNTS_ID      ,
DGSL.TARGET_CURRENCY_CODE             ,
DGSL.LAST_UPDATE_DATE                 ,
DGSL.SECONDARY_RELATIONSHIP_ID        ,
DGSL.SECONDARY_SOURCE_LEDGER_ID       ,
DGSL.SECONDARY_TARGET_CURRENCY_CODE   ,
DGSL.SECONDARY_LEDGER_NAME            ,
DGSL.SECONDARY_LEDGER_SHORT_NAME      ,
DGSL.SECONDARY_LEDGER_CATEGORY_CODE   ,
DGSL.SECONDARY_RELATIONSHIP_TYPE_CODE ,
DGSL.SECONDARY_STATUS_CODE            ,

        gl_prd.period_year,
        gl_prd.period_num,
        gl_prd.start_date                                           AS period_start_date,
        gl_prd.end_date                                             AS period_end_date,
        nvl(SUM(begin_balance_dr),
            0)                                                      begin_balance_dr,
        nvl(SUM(begin_balance_cr),
            0)                                                      begin_balance_cr,
        nvl(SUM(period_net_dr),
            0)                                                      period_net_dr,
        nvl(SUM(period_net_cr),
            0)                                                      period_net_cr,
        ( nvl(SUM(begin_balance_dr),
              0) - nvl(SUM(begin_balance_cr),
                       0) )                                                        opening_balance_amt,
        nvl(SUM(period_net_dr),
            0) - nvl(SUM(period_net_cr),
                     0)                                                          AS net_period_balance_amt,
        ( nvl(SUM(begin_balance_dr),
              0) - nvl(SUM(begin_balance_cr),
                       0) ) + ( nvl(SUM(period_net_dr),
                                    0) - nvl(SUM(period_net_cr),
                                             0) )        AS ending_balance_amt,
        greatest(gl_bal.last_update_date, 
        nvl(gl_ldgr.last_update_date,gl_bal.last_update_date),
        nvl(gl_prd.last_update_date,gl_bal.last_update_date),
        nvl(dgl_seg.etl_last_update_date,gl_bal.last_update_date),
        nvl(prd_st.last_update_date,gl_bal.last_update_date),
        nvl(dgsl.last_update_date,gl_bal.last_update_date)
        ) AS src_last_update_date,
        greatest(gl_bal.UPDATE_DTTM,
        nvl(gl_ldgr.UPDATE_DTTM,gl_bal.UPDATE_DTTM),
        nvl(gl_prd.UPDATE_DTTM,gl_bal.UPDATE_DTTM),
        nvl(dgl_seg.UPDATE_DTTM,gl_bal.UPDATE_DTTM),
        nvl(prd_st.UPDATE_DTTM,gl_bal.UPDATE_DTTM),
        nvl(dgsl.update_dttm,gl_bal.UPDATE_DTTM)
        )          AS etl_last_update_date
  FROM
    ebs_gl_balances gl_bal
    LEFT JOIN (
        SELECT
            DGSL_SKEY,
            TARGET_LEDGER_ID,
            TARGET_LEDGER_NAME,
            TARGET_LEDGER_SHORT_NAME,
            TARGET_LEDGER_DESCRIPTION,
            TARGET_LEDGER_CATEGORY_CODE,
            TARGET_CHART_OF_ACCOUNTS_ID,
            TARGET_CURRENCY_CODE,
            LAST_UPDATE_DATE,
            UPDATE_DTTM,
            SECONDARY_RELATIONSHIP_ID,
            SECONDARY_SOURCE_LEDGER_ID,
            SECONDARY_TARGET_CURRENCY_CODE,
            SECONDARY_LEDGER_NAME,
            SECONDARY_LEDGER_SHORT_NAME,
            SECONDARY_LEDGER_CATEGORY_CODE,
            SECONDARY_RELATIONSHIP_TYPE_CODE,
            SECONDARY_STATUS_CODE            
        FROM DIM_GL_SEC_LEDGER
        --WHERE secondary_status_code = 'CONFIRMED'
    ) dgsl ON gl_bal.ledger_id = dgsl.secondary_source_ledger_id                                                   
        LEFT JOIN ebs_gl_ledgers  gl_ldgr ON gl_bal.ledger_id = gl_ldgr.ledger_id
        LEFT JOIN ebs_gl_periods  gl_prd ON gl_bal.period_name = gl_prd.period_name
                                           AND gl_prd.period_set_name = gl_ldgr.period_set_name
        LEFT JOIN dim_gl_segments dgl_seg ON dgl_seg.code_combination_id = gl_bal.code_combination_id
    -- LEFT JOIN DIM_OPERATING_UNIT DOG ON DOG.SET_OF_BOOKS_ID=TO_CHAR(gl_bal.ledger_id)
        LEFT JOIN EBS_GL_PERIOD_STATUSES PRD_ST ON APPLICATION_ID=101 AND gl_bal.LEDGER_ID=PRD_ST.SET_OF_BOOKS_ID 
                        AND gl_bal.PERIOD_NAME=PRD_ST.PERIOD_NAME
    WHERE
        gl_bal.actual_flag = 'A'        
    GROUP BY
        gl_bal.code_combination_id,
        nvl(dglseg_skey, - 1),
        nvl(DGSL_SKEY,-1),
        gl_ldgr.name,
        gl_ldgr.ledger_id,
        gl_bal.encumbrance_type_id,
        gl_bal.period_name,
        gl_bal.currency_code,
        gl_prd.start_date,
        gl_prd.end_date,
        greatest(gl_bal.last_update_date, 
        nvl(gl_ldgr.last_update_date,gl_bal.last_update_date),
        nvl(gl_prd.last_update_date,gl_bal.last_update_date),
        nvl(dgl_seg.etl_last_update_date,gl_bal.last_update_date),
        nvl(prd_st.last_update_date,gl_bal.last_update_date),
        nvl(dgsl.last_update_date,gl_bal.last_update_date)
        ),
        greatest(gl_bal.UPDATE_DTTM,
        nvl(gl_ldgr.UPDATE_DTTM,gl_bal.UPDATE_DTTM),
        nvl(gl_prd.UPDATE_DTTM,gl_bal.UPDATE_DTTM),
        nvl(dgl_seg.UPDATE_DTTM,gl_bal.UPDATE_DTTM),
        nvl(prd_st.UPDATE_DTTM,gl_bal.UPDATE_DTTM),
        nvl(dgsl.update_dttm,gl_bal.UPDATE_DTTM)
        )     ,    
        nvl(translated_flag, 'Y'),
        gl_prd.period_year,
        gl_prd.period_num,
        CASE  CLOSING_STATUS WHEN 'O' THEN 'Open'
               WHEN 'C' THEN 'Closed'
               WHEN 'F' THEN 'Future Enterable'
               WHEN 'N' THEN 'Never Opened'
               WHEN 'P' THEN 'Permanently Closed'
              ELSE 'NA' 
        END,
        DGSL.TARGET_LEDGER_ID                 ,
DGSL.TARGET_LEDGER_NAME               ,
DGSL.TARGET_LEDGER_SHORT_NAME         ,
DGSL.TARGET_LEDGER_DESCRIPTION        ,
DGSL.TARGET_LEDGER_CATEGORY_CODE      ,
DGSL.TARGET_CHART_OF_ACCOUNTS_ID      ,
DGSL.TARGET_CURRENCY_CODE             ,
DGSL.LAST_UPDATE_DATE                 ,
DGSL.SECONDARY_RELATIONSHIP_ID        ,
DGSL.SECONDARY_SOURCE_LEDGER_ID       ,
DGSL.SECONDARY_TARGET_CURRENCY_CODE   ,
DGSL.SECONDARY_LEDGER_NAME            ,
DGSL.SECONDARY_LEDGER_SHORT_NAME      ,
DGSL.SECONDARY_LEDGER_CATEGORY_CODE   ,
DGSL.SECONDARY_RELATIONSHIP_TYPE_CODE ,
DGSL.SECONDARY_STATUS_CODE;
