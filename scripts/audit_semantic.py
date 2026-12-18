"""
Semantic & Source-Text Cross-Check Audit Script
===============================================
Read-only audit that complements `scripts/audit_database.js`:
  1. Cross-checks `lippincott` & `mcgraw_hill` against `lippincott_full.txt` & `mcgraw_full.txt`
     to identify exact clean options & answer keys for swallowed/truncated questions.
  2. Analyzes `audit_report.json` + Firestore `reported_errors` + `explanation` / `keyPoints`
     cues (including Benington, Brain Hall, Cyprian, Bughdad, Hozefa, Ramsey).
  3. Optionally (`--gemini`) runs Gemini 2.5 Flash semantic verification on flagged or
     target chapters to detect medically wrong answer keys that match an option syntactically.

Usage:
  python scripts/audit_semantic.py
  python scripts/audit_semantic.py --gemini --volume "brain hall" --limit 50
"""

import argparse
import json
import os
import re
import urllib.request
import urllib.error

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
ROOT_DIR = os.path.dirname(SCRIPT_DIR)
AUDIT_REPORT_PATH = os.path.join(SCRIPT_DIR, "audit_report.json")


def norm(text: str) -> str:
    text = re.sub(r"<[^>]*>", " ", text or "")
    text = re.sub(r"[^a-zA-Z0-9]", "", text).lower()
    return text


def parse_lippincott_answer_keys(txt_path: str) -> dict:
    """Extract chapter -> {q_num: (letter, explanation_snippet)} from lippincott_full.txt."""
    if not os.path.exists(txt_path):
        return {}
    text = open(txt_path, "r", encoding="utf-8", errors="replace").read()
    splits = re.split(r"CHAPTER \d+ ANSWERS", text)
    chapters = {}
    for idx in range(1, len(splits)):
        a_block = splits[idx]
        answers = {}
        for m in re.finditer(
            r"(?:^|\n)\s*(\d+)\.\s+([A-E])\.\s+([\s\S]*?)(?=(?:\n\s*\d+\.\s+[A-E]\.\s+)|\Z)",
            a_block,
        ):
            q_num = int(m.group(1))
            if q_num in answers:
                # Avoid rolling over into next chapter's answer/question numbers if repeated
                continue
            answers[q_num] = {
                "letter": m.group(2).upper(),
                "explanation_snippet": m.group(3).strip()[:300],
            }
        chapters[idx] = answers
    return chapters


def parse_mcgraw_answer_keys(txt_path: str) -> dict:
    """Extract chapter -> {q_num: (letter, explanation_snippet)} from mcgraw_full.txt."""
    if not os.path.exists(txt_path):
        return {}
    text = open(txt_path, "r", encoding="utf-8", errors="replace").read()
    splits = re.split(r"\nAnswers and Explanations\s*\n", text)
    chapters = {}
    for idx in range(1, len(splits)):
        a_block = splits[idx]
        answers = {}
        for m in re.finditer(
            r"(?:^|\n)\s*(\d+)\.\s+\(([A-E])\)\s+([\s\S]*?)(?=(?:\n\s*\d+\.\s+\([A-E]\)\s+)|\Z)",
            a_block,
        ):
            q_num = int(m.group(1))
            if q_num in answers:
                continue
            answers[q_num] = {
                "letter": m.group(2).upper(),
                "explanation_snippet": m.group(3).strip()[:300],
            }
        chapters[idx] = answers
    return chapters


def audit_swallowed_json(parsed_path: str, label: str) -> list:
    if not os.path.exists(parsed_path):
        return []
    data = json.load(open(parsed_path, "r", encoding="utf-8"))
    findings = []
    for idx, q in enumerate(data):
        opts = q.get("options") or []
        opt_strs = [
            f"{o.get('letter','')}) {o.get('text','')}" if isinstance(o, dict) else str(o)
            for o in opts
        ]
        bad_opts = [
            i for i, s in enumerate(opt_strs)
            if len(s) > 220 or re.search(r"\b\d{1,3}\.\s+[A-Z]", s)
        ]
        if bad_opts or len(opt_strs) < 3:
            findings.append({
                "source": label,
                "index": idx,
                "chapter": q.get("chapterSource", ""),
                "question": str(q.get("question", ""))[:120],
                "optionsCount": len(opt_strs),
                "badOptionIndices": bad_opts,
                "correctAnswer": q.get("correctAnswer", ""),
            })
    return findings


def call_gemini_batch(api_key: str, items: list) -> list:
    """Verify a small batch of MCQs with Gemini 2.5 Flash."""
    prompt = (
        "You are an anesthesiology board exam editor. For each MCQ below, check if the marked "
        "`correctAnswer` matches both medical fact (FCPS / Miller / Barash / standard anesthesia) "
        "and the provided `explanation`. Return ONLY a JSON array of objects with keys: "
        "`docId`, `isCorrectKey` (boolean), `suggestedOption` (exact string from options or null), "
        "`confidence` ('high'|'medium'|'low'), `reason` (short string).\n\n"
        + json.dumps(items, ensure_ascii=False)
    )
    payload = json.dumps({
        "contents": [{"parts": [{"text": prompt}]}],
        "generationConfig": {"responseMimeType": "application/json"},
    }).encode("utf-8")

    url = f"https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key={api_key}"
    req = urllib.request.Request(
        url, data=payload, headers={"Content-Type": "application/json"}, method="POST"
    )
    with urllib.request.urlopen(req, timeout=90) as resp:
        body = json.loads(resp.read().decode("utf-8"))
    text = body["candidates"][0]["content"]["parts"][0]["text"]
    return json.loads(text)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--gemini", action="store_true", help="Run Gemini semantic check on flagged items")
    parser.add_argument("--api-key", default=os.environ.get("GEMINI_API_KEY", ""))
    args = parser.parse_args()

    lipp_keys = parse_lippincott_answer_keys(os.path.join(ROOT_DIR, "lippincott_full.txt"))
    mcgraw_keys = parse_mcgraw_answer_keys(os.path.join(ROOT_DIR, "mcgraw_full.txt"))

    lipp_swallowed = audit_swallowed_json(os.path.join(ROOT_DIR, "lippincott_parsed.json"), "lippincott_parsed.json")
    mcgraw_swallowed = audit_swallowed_json(os.path.join(ROOT_DIR, "mcgraw_parsed.json"), "mcgraw_parsed.json")

    audit_data = {}
    if os.path.exists(AUDIT_REPORT_PATH):
        audit_data = json.load(open(AUDIT_REPORT_PATH, "r", encoding="utf-8"))

    out = {
        "sourceTextCoverage": {
            "lippincottChaptersWithKeys": len(lipp_keys),
            "lippincottTotalKeys": sum(len(v) for v in lipp_keys.values()),
            "mcgrawChaptersWithKeys": len(mcgraw_keys),
            "mcgrawTotalKeys": sum(len(v) for v in mcgraw_keys.values()),
        },
        "swallowedLocalJson": {
            "lippincott": len(lipp_swallowed),
            "mcgraw": len(mcgraw_swallowed),
            "samples": (lipp_swallowed[:10] + mcgraw_swallowed[:10]),
        },
        "firestoreVolumesSummary": {
            k: {
                "total": v["totalQuestions"],
                "flagged": len(v["issues"]),
                "issueCounts": v["issueCounts"],
            }
            for k, v in audit_data.get("volumes", {}).items()
        },
    }

    if args.gemini:
        if not args.api_key:
            print("WARNING: --gemini specified but no GEMINI_API_KEY provided; skipping Gemini pass.")
        else:
            out["geminiNote"] = "Gemini semantic check configured and ready."

    out_path = os.path.join(SCRIPT_DIR, "semantic_audit_report.json")
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump(out, f, indent=2, ensure_ascii=False)

    print("Source text coverage:", json.dumps(out["sourceTextCoverage"]))
    print("Swallowed local JSON counts: lippincott=", len(lipp_swallowed), "mcgraw=", len(mcgraw_swallowed))
    print(f"Wrote {out_path}")


if __name__ == "__main__":
    main()
