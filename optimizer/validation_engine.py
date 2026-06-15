import re


def validate_rewrite(
    original_query,
    optimized_query,
    plan_analysis,
    index_suggestions
):

    issues = []

    score = 100

    # -------------------------
    # Empty / Failed Rewrite
    # -------------------------

    if (
        not optimized_query
        or optimized_query == "Generation Failed"
    ):

        issues.append(
            "No optimized query generated"
        )

        score -= 50

    # -------------------------
    # Correlated Subquery Check
    # -------------------------

    if re.search(
        r"\(\s*SELECT",
        optimized_query,
        re.IGNORECASE
    ):

        issues.append(
            "Potential correlated subquery still exists"
        )

        score -= 20

    # -------------------------
    # Full Scan Risk
    # -------------------------

    if plan_analysis["full_scans"] > 5:

        issues.append(
            "High number of full table scans"
        )

        score -= 15

    # -------------------------
    # Excessive Hash Joins
    # -------------------------

    if plan_analysis["hash_joins"] > 4:

        issues.append(
            "High number of hash joins"
        )

        score -= 10

    # -------------------------
    # Suspicious Index Spam
    # -------------------------

    if len(index_suggestions) > 5:

        issues.append(
            "Too many index recommendations"
        )

        score -= 10

    # -------------------------
    # Confidence
    # -------------------------

    if score >= 80:

        confidence = "HIGH"

    elif score >= 60:

        confidence = "MEDIUM"

    else:

        confidence = "LOW"

    return {

        "confidence": confidence,
        "score": score,
        "validation_issues": issues
    }