import streamlit as st


def render_analysis(result):

    if not result:
        return

    features = result["features"]
    plan = result["plan_analysis"]

    # =====================
    # TOP SECTION
    # =====================

    left, divider, right = st.columns(
        [1, 0.03, 1]
    )

    with left:

        st.subheader(
            "SQL Complexity"
        )

        r1c1, r1c2 = st.columns(2)

        r1c1.metric(
            "Subqueries",
            features["subqueries"]
        )

        r1c2.metric(
            "Joins",
            features["joins"]
        )

        r2c1, r2c2 = st.columns(2)

        r2c1.metric(
            "Aggregates",
            features["aggregates"]
        )

        r2c2.metric(
            "Functions",
            features["functions"]
        )

    with divider:

        st.markdown(
            """
            <div style="
                border-left:1px solid #374151;
                height:220px;
                margin:auto;
            ">
            </div>
            """,
            unsafe_allow_html=True
        )

    with right:

        st.subheader(
            "Plan Analysis"
        )

        r1c1, r1c2 = st.columns(2)

        r1c1.metric(
            "Full Scans",
            plan["full_scans"]
        )

        r1c2.metric(
            "Hash Joins",
            plan["hash_joins"]
        )

        r2c1, r2c2 = st.columns(2)

        r2c1.metric(
            "Nested Loops",
            plan["nested_loops"]
        )

        r2c2.metric(
            "Sorts",
            plan["sorts"]
        )

    st.markdown("---")

    # =====================
    # ISSUES
    # =====================

    st.subheader(
        "Detected Issues"
    )

    if result["issues"]:

        for issue in result["issues"]:

            issue = (
                issue
                .replace("_", " ")
                .title()
            )

            st.markdown(
                f"🔸 {issue}"
            )

    else:

        st.success(
            "No issues detected"
        )