import json

from groq import Groq
from decouple import config


# =====================================================
# GROQ CLIENT
# =====================================================

client = Groq(
    api_key=config("GROQ_API_KEY")
)


# =====================================================
# LLM REWRITE
# =====================================================

def generate_llm_rewrite(
    query,
    features,
    plan,
    issues
):

    prompt = f"""
You are a Senior Oracle SQL Performance Engineer.

Analyze the SQL query and execution plan.

Original Query:
{query}

AST Features:
{json.dumps(features, indent=2)}

Execution Plan Analysis:
{json.dumps(plan, indent=2)}

Detected Issues:
{json.dumps(issues, indent=2)}

Your goals:

1. Preserve query output semantics.
2. Remove correlated subqueries when possible.
3. Replace inefficient IN clauses with EXISTS or JOIN.
4. Reduce repeated scans.
5. Improve join strategy.
6. Improve index utilization.
7. Suggest indexes only when justified.
8. Return production-ready Oracle SQL.

Return ONLY VALID MINIFIED JSON.

optimized_query must be a SINGLE STRING.

Replace all newlines with \\n.

Example:

{{
    "optimized_query":"SELECT *\\nFROM EMP",
    "reason":"Removed correlated subquery",
    "estimated_benefit":"20-40%",
    "index_suggestions":[]
}}

Do not include raw line breaks inside JSON values.

Required JSON format:

{{
    "optimized_query":"...",
    "reason":"...",
    "estimated_benefit":"...",
    "index_suggestions":[
        {{
            "ddl":"CREATE INDEX ...",
            "justification":"..."
        }}
    ]
}}

Rules:

- No markdown
- No code fences
- No explanation outside JSON
- SQL keywords uppercase
- Format SQL cleanly
- Oracle syntax only
"""

    try:

        response = client.chat.completions.create(
            model="llama-3.3-70b-versatile",
            temperature=0.2,
            messages=[
                {
                    "role": "user",
                    "content": prompt
                }
            ]
        )

        content = (
            response
            .choices[0]
            .message
            .content
            .strip()
        )

        content = (
            content
            .replace("```json", "")
            .replace("```", "")
            .strip()
        )

        start = content.find("{")
        end = content.rfind("}") + 1

        if start != -1 and end > start:
            content = content[start:end]

        print("=" * 100)
        print(content)
        print("=" * 100)

        try:
            return json.loads(content)

        except Exception:

            import re

            query_match = re.search(
                r'"optimized_query"\s*:\s*"(.+?)"\s*,\s*"reason"',
                content,
                re.DOTALL
            )

            if query_match:

                return {
                    "optimized_query": query_match.group(1),
                    "reason": "Recovered from malformed JSON",
                    "estimated_benefit": "-",
                    "index_suggestions": []
                }

            return {
                "optimized_query": content,
                "reason": "Raw LLM response displayed because JSON parsing failed.",
                "estimated_benefit": "-",
                "index_suggestions": []
            }

    except Exception as e:

        return {

            "optimized_query":
            "Generation Failed",

            "reason":
            str(e),

            "estimated_benefit":
            "-",

            "index_suggestions":[]
        }








# import json

# from google import genai
# from decouple import config


# client = genai.Client(
#     api_key=config("GEMINI_API_KEY")
# )


# def generate_llm_rewrite(
#     query,
#     features,
#     plan,
#     issues
# ):

#     prompt = f"""
# You are a Senior Oracle SQL Performance Engineer.

# Analyze the SQL query and execution plan.

# Original Query:
# {query}

# AST Features:
# {json.dumps(features, indent=2)}

# Execution Plan:
# {json.dumps(plan, indent=2)}

# Detected Issues:
# {issues}

# Rules:

# 1. Preserve query output semantics.
# 2. Remove correlated subqueries when possible.
# 3. Replace nested IN clauses with JOIN or EXISTS.
# 4. Improve index utilization.
# 5. Reduce repeated scans.
# 6. Suggest indexes only when justified.

# Return ONLY VALID JSON.

# Required JSON format:

# {{
#   "optimized_query":"...",
#   "reason":"...",
#   "estimated_benefit":"20-40%",
#   "index_suggestions":[
#     {{
#       "ddl":"CREATE INDEX ...",
#       "justification":"..."
#     }}
#   ]
# }}
# """

#     try:

#         response = client.models.generate_content(
#             model="gemini-2.0-flash",
#             contents=prompt
#         )

#         content = response.text.strip()

#         content = (
#             content
#             .replace("```json", "")
#             .replace("```", "")
#             .strip()
#         )

#         start = content.find("{")
#         end = content.rfind("}") + 1

#         if start != -1 and end != 0:
#             content = content[start:end]

#         try:

#             return json.loads(content)

#         except Exception as e:

#             return {

#                 "optimized_query":
#                     "Generation Failed",

#                 "reason":
#                     f"JSON Parse Error: {str(e)}",

#                 "estimated_benefit":
#                     "-",

#                 "index_suggestions":
#                     []
#             }

#     except Exception as e:

#         return {

#             "optimized_query":
#                 "Generation Failed",

#             "reason":
#                 str(e),

#             "estimated_benefit":
#                 "-",

#             "index_suggestions":
#                 []
#         }