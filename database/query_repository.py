import pandas as pd

def get_top_queries(conn, top_k):

    sql = f"""
    SELECT
        SQL_KEY,
        SQL_ID,
        EXECUTIONS,
        ELAPSED_TIME,
        BUFFER_GETS,
        DISK_READS,
        IMPACT_SCORE
    FROM QUERY_IMPACT_SCORE_VW
    ORDER BY IMPACT_SCORE DESC
    FETCH FIRST {top_k} ROWS ONLY
    """

    return pd.read_sql(sql, conn)


def get_query_details(conn, sql_key):

    cursor = conn.cursor()

    cursor.execute("""
        SELECT
            qc.SQL_KEY,
            qc.SQL_ID,
            qc.QUERY_TEXT,

            v.EXECUTIONS,
            v.ELAPSED_TIME,
            v.BUFFER_GETS,
            v.DISK_READS,
            v.IMPACT_SCORE

        FROM QUERY_CATALOG qc

        JOIN QUERY_IMPACT_SCORE_VW v
            ON qc.SQL_KEY = v.SQL_KEY

        WHERE qc.SQL_KEY = :1
    """, [sql_key])

    return cursor.fetchone()