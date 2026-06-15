import re
import sqlglot


def normalize_query(query):

    if hasattr(query, "read"):
        query = query.read()

    query = str(query)

    query = re.sub(r'--.*', '', query)
    query = re.sub(r'\s+', ' ', query)

    return query.strip().upper()


def parse_query(query):

    try:
        return sqlglot.parse_one(query)

    except Exception:
        return None


def extract_features(ast):

    features = {

        "subqueries": 0,
        "joins": 0,
        "aggregates": 0,
        "functions": 0,
        "group_by": False,
        "where_exists": False,
        "where_in": False
    }

    if ast is None:
        return features

    for node in ast.walk():

        node_type = type(node).__name__

        if node_type == "Subquery":
            features["subqueries"] += 1

        elif node_type == "Join":
            features["joins"] += 1

        elif node_type in [
            "Count",
            "Sum",
            "Avg",
            "Max",
            "Min"
        ]:
            features["aggregates"] += 1

        elif node_type == "Anonymous":
            features["functions"] += 1

        elif node_type == "In":
            features["where_in"] = True

    if ast.find(sqlglot.expressions.Group):
        features["group_by"] = True

    return features


def analyze_plan(plan_lines):

    plan_blob = "\n".join(plan_lines)

    return {

        "full_scans":
            plan_blob.count("TABLE ACCESS FULL"),

        "hash_joins":
            plan_blob.count("HASH JOIN"),

        "nested_loops":
            plan_blob.count("NESTED LOOPS"),

        "sorts":
            plan_blob.count("SORT"),

        "aggregates":
            plan_blob.count("AGGREGATE"),

        "correlated_subqueries":
            plan_blob.count("VW_SSQ")
    }


def detect_problems(features, plan):

    issues = []

    if (
        features["where_in"]
        and
        features["subqueries"] > 0
    ):
        issues.append("NESTED_IN_SUBQUERY")

    if plan["full_scans"] > 0:
        issues.append("FULL_TABLE_SCAN")

    if plan["hash_joins"] > 1:
        issues.append("MULTIPLE_HASH_JOINS")

    if plan["correlated_subqueries"] > 0:
        issues.append("CORRELATED_SUBQUERY")

    if plan["aggregates"] > 0:
        issues.append("AGGREGATION_HOTSPOT")

    return issues