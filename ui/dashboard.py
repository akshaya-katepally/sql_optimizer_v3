from st_aggrid import AgGrid
from st_aggrid import GridOptionsBuilder

gb = GridOptionsBuilder.from_dataframe(df)

gb.configure_selection(
    "single",
    use_checkbox=False
)

gb.configure_grid_options(
    rowSelection="single"
)

grid_response = AgGrid(
    df,
    gridOptions=gb.build(),
    height=325,
    fit_columns_on_grid_load=True,
    theme="streamlit"
)

selected_rows = grid_response["selected_rows"]

if (
    selected_rows is None
    or len(selected_rows) == 0
):
    selected_sql_key = int(
        df.iloc[0]["SQL_KEY"]
    )
else:
    selected_sql_key = int(
        selected_rows.iloc[0]["SQL_KEY"]
        if hasattr(selected_rows, "iloc")
        else selected_rows[0]["SQL_KEY"]
    )

details = get_query_details(
    conn,
    selected_sql_key
)