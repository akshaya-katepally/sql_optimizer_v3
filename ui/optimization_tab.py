import streamlit as st


def render_optimization(result):

    if not result:
        return

    rewrite = result["llm_rewrite"]

    validation = result.get(
        "validation",
        {}
    )

    if not rewrite:

        rewrite = {

            "optimized_query":
            "No rewrite generated.",

            "reason":
            "LLM did not return a result.",

            "estimated_benefit":
            "-",

            "index_suggestions":[]
        }

    

    # ==================================
    # QUERY COMPARISON
    # ==================================

    st.subheader("Query Comparison")

    q1, q2 = st.columns(2)

    with q1:

        st.markdown("##### Original Query")

        st.code(
            st.session_state.get(
                "query_text",
                "No query available"
            ),
            language="sql"
        )

    with q2:

        st.markdown("##### Optimized Query")

        st.code(
            rewrite.get(
                "optimized_query",
                "No rewrite generated"
            ),
            language="sql"
        )

    st.markdown("---")


    # ==================================

    # VALIDATION RESULTS
    validation = result.get(
        "validation",
        {}
    )

    confidence = validation.get(
        "confidence",
        "UNKNOWN"
    )

    score = validation.get(
        "score",
        0
    )

    issues = validation.get(
        "validation_issues",
        []
    )

    left, right = st.columns(2)

    with left:

        with st.container():

            st.subheader(
                "Optimization Confidence"
            )

            st.metric(
                "Confidence Score",
                f"{score}/100"
            )

            if confidence == "HIGH":
                st.success("HIGH")

            elif confidence == "MEDIUM":
                st.warning("MEDIUM")

            else:
                st.error("LOW")

    with right:

        with st.container():

            st.subheader(
                "Validation Findings"
            )

            if issues:

                for issue in issues:

                    st.markdown(
                        f"• {issue}"
                    )

            else:

                st.success(
                    "No validation issues detected"
                )

    st.markdown("---")

    # ==================================
    # IMPACT + INDEXES
    # ==================================

    c1, c2 = st.columns(2)

    with c1:

        st.subheader("Impact Summary")

        st.markdown(
            rewrite.get(
                "reason",
                "No impact summary available."
            )
        )

    with c2:

        st.subheader("Index Suggestions")

        indexes = rewrite.get(
            "index_suggestions",
            []
        )

        if indexes:

            for i, idx in enumerate(indexes, start=1):

                with st.container():

                    if isinstance(idx, dict):

                        st.code(
                            idx.get(
                                "ddl",
                                ""
                            ),
                            language="sql"
                        )

                        st.caption(
                            idx.get(
                                "justification",
                                ""
                            )
                        )

                    else:

                        st.code(
                            str(idx),
                            language="sql"
                        )

        else:

            st.info(
                "No index recommendations."
            )

    st.markdown("---")

    # ==================================
    # PERFORMANCE IMPACT
    # ==================================

    st.subheader("Performance Impact")

    m1, m2, m3, m4 = st.columns(4)

    m1.metric(
        "Expected Gain",
        rewrite.get(
            "estimated_benefit",
            "-"
        )
    )

    m2.metric(
        "Full Scans",
        f"{result['plan_analysis']['full_scans']}"
    )

    m3.metric(
        "Hash Joins",
        f"{result['plan_analysis']['hash_joins']}"
    )

    m4.metric(
        "Sort Operations",
        f"{result['plan_analysis']['sorts']}"
    )