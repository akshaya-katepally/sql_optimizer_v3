import streamlit as st

def render_execution_plan(plan):

    if not plan:
        return

    plan_text = plan["text"]

    c1,c2,c3,c4 = st.columns(4)

    c1.metric(
        "Full Scans",
        plan_text.count("TABLE ACCESS FULL")
    )

    c2.metric(
        "Hash Joins",
        plan_text.count("HASH JOIN")
    )

    c3.metric(
        "Sorts",
        plan_text.count("SORT")
    )

    c4.metric(
        "Views",
        plan_text.count("VIEW")
    )

    st.code(plan_text)