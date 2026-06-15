import streamlit as st

import pandas as pd

from st_aggrid import AgGrid
from st_aggrid import GridOptionsBuilder

from database.connection import get_connection
from database.query_repository import (
    get_top_queries,
    get_query_details
)

from database.explain_plan import (
    generate_explain_plan
)

from ui.execution_plan_tab import (
    render_execution_plan
)

from ui.analysis_tab import (
    render_analysis
)

from ui.optimization_tab import (
    render_optimization
)

from optimizer.optimizer_engine import optimize_query


st.set_page_config(
    page_title="Query Optimizer",
    layout="wide",
    initial_sidebar_state="collapsed"
)

st.markdown("""
<style>

.block-container{
    max-width:100%;
    padding-top:1rem;
    padding-left:2rem;
    padding-right:2rem;
}

</style>
""", unsafe_allow_html=True)


if "plan" not in st.session_state:
    st.session_state["plan"] = None

if "optimization_result" not in st.session_state:
    st.session_state["optimization_result"] = None

if "query_text" not in st.session_state:
    st.session_state["query_text"] = None

if "show_results" not in st.session_state:
    st.session_state["show_results"] = False

conn = get_connection()

st.title("Query Optimization Accelerator")

top_k = st.selectbox(
    "Top Queries",
    [5, 10, 25, 50, 100],
    index=0
)

df = get_top_queries(conn, top_k)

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

# Default = highest impact query
selected_sql_key = int(
    df.iloc[0]["SQL_KEY"]
)

if isinstance(selected_rows, pd.DataFrame):

    if not selected_rows.empty:

        selected_sql_key = int(
            selected_rows.iloc[0]["SQL_KEY"]
        )

elif isinstance(selected_rows, list):

    if len(selected_rows) > 0:

        selected_sql_key = int(
            selected_rows[0]["SQL_KEY"]
        )

details = get_query_details(
    conn,
    selected_sql_key
)

(
    sql_key,
    sql_id,
    query_text,
    executions,
    elapsed,
    buffer_gets,
    disk_reads,
    impact_score
) = details

if hasattr(query_text, "read"):
    query_text = query_text.read()

query_text = str(query_text)


st.markdown("---")

m1,m2,m3,m4 = st.columns(4)

m1.metric(
    "Executions",
    f"{executions:,}"
)

m2.metric(
    "Elapsed Time",
    f"{elapsed:,}"
)

m3.metric(
    "Buffer Gets",
    f"{buffer_gets:,}"
)

m4.metric(
    "Impact Score",
    impact_score
)

st.subheader("Original Query")

preview = "\n".join(
    query_text.splitlines()[:12]
)

st.code(
    preview,
    language="sql"
)

if len(query_text.splitlines()) > 12:

    with st.expander("Show Full Query"):

        st.code(
            query_text,
            language="sql"
        )






b1,b2,b3 = st.columns(3)

with b1:

    if st.button(
        "Get Explain Plan",
        use_container_width=True
    ):

        plan = generate_explain_plan(
            conn,
            selected_sql_key
        )

        st.session_state["plan"] = plan
        st.session_state["query_text"] = query_text

with b2:

    if st.button(
        "Get Plan Analysis",
        use_container_width=True
    ):

        plan = generate_explain_plan(
            conn,
            selected_sql_key
        )

        st.session_state["plan"] = plan

        result = optimize_query(
            query_text,
            plan["raw"]
        )

        st.session_state["optimization_result"] = result
        st.session_state["query_text"] = query_text

with b3:

    if st.button(
        "Get Optimization",
        use_container_width=True
    ):

        plan = generate_explain_plan(
            conn,
            selected_sql_key
        )

        st.session_state["plan"] = plan

        result = optimize_query(
            query_text,
            plan["raw"]
        )

        st.session_state["optimization_result"] = result

        st.session_state["query_text"] = query_text





tab1, tab2, tab3 = st.tabs(
    [
        "Execution Plan",
        "Analysis",
        "Optimization"
    ]
)

with tab1:
    render_execution_plan(
        st.session_state["plan"]
    )

with tab2:
    render_analysis(
        st.session_state["optimization_result"]
    )

with tab3:
    render_optimization(
        st.session_state["optimization_result"]
    )
