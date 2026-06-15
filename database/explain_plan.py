def generate_explain_plan(conn, sql_key):

    cursor = conn.cursor()

    cursor.execute("""
        SELECT QUERY_TEXT
        FROM QUERY_CATALOG
        WHERE SQL_KEY = :1
    """,[sql_key])

    row = cursor.fetchone()

    if not row:
        return None

    query_text = row[0]

    if hasattr(query_text,"read"):
        query_text = query_text.read()

    query_text = query_text.strip().rstrip(";")

    cursor.execute(f"""
        EXPLAIN PLAN FOR
        {query_text}
    """)

    cursor.execute("""
        SELECT PLAN_TABLE_OUTPUT
        FROM TABLE(DBMS_XPLAN.DISPLAY())
    """)

    rows = cursor.fetchall()

    plan_lines = [r[0] for r in rows]

    return {
        "raw":plan_lines,
        "text":"\n".join(plan_lines)
    }