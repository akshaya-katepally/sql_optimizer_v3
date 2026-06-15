from optimizer.plan_analyzer import (
    normalize_query,
    parse_query,
    extract_features,
    analyze_plan,
    detect_problems
)

from optimizer.llm_optimizer import (
    generate_llm_rewrite
)


from optimizer.validation_engine import (
    validate_rewrite
)


def optimize_query(
    query_text,
    plan_lines
):

    normalized = normalize_query(
        query_text
    )

    ast = parse_query(
        normalized
    )

    features = extract_features(
        ast
    )

    plan = analyze_plan(
        plan_lines
    )

    issues = detect_problems(
        features,
        plan
    )

    llm_rewrite = generate_llm_rewrite(
        query_text,
        features,
        plan,
        issues
    )

    validation = validate_rewrite(
        query_text,
        llm_rewrite.get(
            "optimized_query",
            ""
        ),
        plan,
        llm_rewrite.get(
            "index_suggestions",
            []
        )
    )

    return {

        "features": features,

        "plan_analysis": plan,

        "issues": issues,

        "llm_rewrite": llm_rewrite,

        "validation": validation
    }