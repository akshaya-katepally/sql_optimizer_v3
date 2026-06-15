import os
import oracledb

conn = oracledb.connect(
    user="ACCELERATOR_V3",
    password="accelerator123",
    dsn="localhost/XEPDB1"
)

cursor = conn.cursor()

folder = r"./workload_queries"

# --------------------------------------------------
# STEP 1 - LOAD NEW QUERIES
# --------------------------------------------------

for file in os.listdir(folder):

    if file.endswith(".sql"):

        with open(
            os.path.join(folder, file),
            "r",
            encoding="utf-8"
        ) as f:

            sql_text = f.read()

        cursor.execute(
            """
            SELECT COUNT(*)
            FROM QUERY_WORKLOAD
            WHERE DBMS_LOB.COMPARE(
                QUERY_TEXT,
                :1
            ) = 0
            """,
            [sql_text]
        )

        exists = cursor.fetchone()[0]

        if exists == 0:

            cursor.execute(
                """
                INSERT INTO QUERY_WORKLOAD
                (
                    QUERY_FILE_NAME,
                    QUERY_TEXT
                )
                VALUES
                (
                    :1,
                    :2
                )
                """,
                [file, sql_text]
            )

            print(f"Loaded: {file}")

conn.commit()

# --------------------------------------------------
# STEP 2 - AUTO MAP SQL_ID
# --------------------------------------------------

cursor.execute(
    """
    SELECT
        QUERY_KEY,
        QUERY_TEXT
    FROM QUERY_WORKLOAD
    WHERE SQL_ID IS NULL
    """
)

rows = cursor.fetchall()

for query_key, query_text in rows:

    query_text = query_text.read()
    snippet = query_text[:500]

    cursor.execute(
        """
        SELECT sql_id
        FROM
        (
            SELECT
                sql_id,
                last_active_time
            FROM v$sql
            WHERE UPPER(sql_fulltext)
                  LIKE '%' || UPPER(:1) || '%'
            ORDER BY last_active_time DESC
        )
        WHERE ROWNUM = 1
        """,
        [snippet]
    )

    result = cursor.fetchone()

    if result:

        sql_id = result[0]

        cursor.execute(
            """
            UPDATE QUERY_WORKLOAD
            SET SQL_ID = :1
            WHERE QUERY_KEY = :2
            """,
            [sql_id, query_key]
        )

        print(
            f"Mapped QUERY_KEY={query_key}"
            f" -> SQL_ID={sql_id}"
        )

conn.commit()

# --------------------------------------------------
# STEP 3 - RUN ACCELERATOR REFRESH
# --------------------------------------------------

cursor.callproc("REFRESH_ACCELERATOR")

conn.commit()

cursor.close()
conn.close()

print("Accelerator refresh complete.")