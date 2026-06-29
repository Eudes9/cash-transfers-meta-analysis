# 03_extract_groq.py
# Extract key variables from PDFs using Groq API
# Input  : data/pdfs/ + data/extracted/extraction_log.csv
# Output : data/extracted/llm_extractions.csv

from groq import Groq
import pymupdf
import pandas as pd
import json
import os
import time

# ── 1. Configuration ───────────────────────────────────────────────────────────

PDF_DIR     = "data/pdfs"
LOG_PATH    = "data/extracted/extraction_log.csv"
OUTPUT_PATH = "data/extracted/llm_extractions.csv"

client = Groq(api_key=os.environ.get("GROQ_API_KEY"))

# ── 2. Extraction prompt ───────────────────────────────────────────────────────

PROMPT = """You MUST respond with ONLY a valid JSON object. No introduction, no explanation, no "Based on the text...".If a field cannot be found, use null.Do not write anything before or after the JSON object.
You are an expert data extraction assistant specializing in econometric and randomized controlled trial (RCT) papers. Your task is to extract specific treatment effect data from an academic paper and format it into a clean JSON object.

Please analyze the provided text/document and populate the following JSON schema.

### Extraction Rules:

1. **Effect Size & Standard Error:** Look specifically for the primary regression tables (often found in the main text or the Appendix). The treatment effect coefficient is typically the top number, and the Standard Error (SE) is almost always the number inside parentheses directly beneath it.

2. **Table-Specific Search:** Look specifically for rows matching terms like "Total Expenditure", "Household Consumption", "Total Consumption", "Income", or "Assets". Check the column headers carefully to distinguish between:
   - Treatment Effect columns (often Column 1 or 2) — this is where effect_size and se come from
   - Control Group Mean/SD columns (often the last columns) — this is where control_sd comes from

3. **Critical Distinction — SE vs SD:**
   - SE (Standard Error) is the precision of the treatment effect estimate. It is always small relative to the effect size and found in parentheses beneath the coefficient in regression tables.
   - SD (Standard Deviation) is the spread of the outcome variable in the control group. It is usually much larger and found in a separate "Control Mean" or "Baseline SD" column.
   - NEVER confuse these two. If unsure, report null rather than guess.

4. **Sample Sizes:** Look at the bottom rows of the regression tables (often labeled "Observations", "N", or described in the table footnotes) to find the sample sizes for the treatment and control groups.

5. **No Guessing:** If a specific field is not mentioned anywhere in the text, tables, or appendix, render it as null. Do not invent data.

6. **Estimator Priority:** Prioritize ITT (Intent-to-Treat) estimates over IV, TOT, or LATE. If only IV is available, use it and note it in the confidence_note field.

7. **Standardization:** If the effect size is in local currency or absolute units, also extract the standard deviation of the outcome variable for the control group at baseline so we can compute the Standardised Mean Difference (SMD). Add this value in a field called "control_sd".

8. **Appendix Priority:** If the main text lacks specifics, prioritize checking the Appendix tables and their footnotes.

### Target JSON Format:
{
  "conditionality": "Whether the transfer was Conditional (CCT) or Unconditional (UCT)",
  "outcome_type": "The category of the outcome (e.g., consumption, income, assets)",
  "outcome_label": "The specific variable name as labeled in the table",
  "effect_size": [Float: The exact treatment effect coefficient],
  "se": [Float: The standard error found in parentheses beneath the coefficient in the regression table],
  "se_source": "The exact Table and Column number where the SE was found",
  "control_sd": [Float: Standard deviation of the outcome for the control group at baseline, or null],
  "n_treatment": [Integer: sample size of the treatment group],
  "n_control": [Integer: sample size of the control group],
  "transfer_amount_usd": [Float: Nominal USD value of the transfer],
  "transfer_amount_note": "Any notes on currency conversion or PPP values",
  "transfer_duration_months": [Integer: Duration of the transfer program],
  "recipient_gender": "male, female, or both",
  "urban_rural": "urban, rural, or both",
  "country": "Country where the study took place",
  "estimator": "The statistical estimator used (e.g., OLS, IV, ITT, DiD)",
  "confidence": "high, medium, or low based on data completeness",
  "confidence_note": "A brief explanation of why you assigned this confidence level"
}

Please extract the data now. If the main text lacks specifics, prioritize checking the Appendix tables and their footnotes."""
# ── 3. Helper functions ────────────────────────────────────────────────────────

def extract_text_from_pdf(pdf_path, max_chars=8000):
    doc = pymupdf.open(pdf_path)
    full_text = ""
    for page in doc:
        full_text += page.get_text()
    doc.close()

    if len(full_text) < 500:
        return full_text

    # Take first 1500 chars (abstract) + last 6500 chars (results/tables)
    intro = full_text[:1500]
    results = full_text[-(max_chars - 1500):]
    return intro + "\n\n...\n\n" + results

def extract_from_text(text):
    response = client.chat.completions.create(
        model="llama-3.3-70b-versatile",
        messages=[
            {"role": "system", "content": PROMPT},
            {"role": "user", "content": f"Extract data from this RCT paper:\n\n{text}"}
        ],
        temperature=0,
        max_tokens=1000
    )
    return response.choices[0].message.content

def parse_response(raw_text):
    try:
        clean = raw_text.strip().replace("```json", "").replace("```", "").strip()
        return json.loads(clean), "success"
    except json.JSONDecodeError:
        print(f"  → Raw response preview: {raw_text[:200]}")  # ajoute cette ligne
        return None, "json_parse_error"

# ── 4. Load log — only process downloaded PDFs not yet extracted ──────────────

df_log = pd.read_csv(LOG_PATH)
df_downloaded = df_log[
    df_log["status"].isin(["downloaded", "already_exists"])
].copy()

# Skip studies already successfully extracted with a valid SE
if os.path.exists(OUTPUT_PATH):
    df_existing = pd.read_csv(OUTPUT_PATH)
    already_done = df_existing[
        (df_existing["extraction_status"] == "success") &
        (df_existing["se"].notna())
    ]["study_id"].tolist()
    df_downloaded = df_downloaded[
        ~df_downloaded["study_id"].isin(already_done)
    ]
    print(f"Already extracted with SE: {len(already_done)} — skipping")

print(f"PDFs to process: {len(df_downloaded)}")
# ── 5. Main extraction loop ───────────────────────────────────────────────────

# ── 5. Main extraction loop ───────────────────────────────────────────────────

results = []

for i, row in df_downloaded.iterrows():
    study_id = row["study_id"]
    pdf_path = row["pdf_path"]

    print(f"[{i+1}/{len(df_downloaded)}] {study_id}")

    if not isinstance(pdf_path, str) or not os.path.exists(pdf_path):
        print(f"  → PDF not found, skipping")
        results.append({"study_id": study_id, "extraction_status": "pdf_not_found"})
        continue

    try:
        text = extract_text_from_pdf(pdf_path)
        if len(text) < 500:
            print(f"  → PDF too short or unreadable, skipping")
            results.append({"study_id": study_id, "extraction_status": "unreadable_pdf"})
            continue

        raw = extract_from_text(text)
        data, parse_status = parse_response(raw)

        # Normalize conditionality values
        if data:
            cond = data.get('conditionality', '')
            if isinstance(cond, str):
                cond_lower = cond.lower()
                if 'unconditional' in cond_lower or 'uct' in cond_lower:
                    data['conditionality'] = 'UCT'
                elif 'conditional' in cond_lower or 'cct' in cond_lower:
                    data['conditionality'] = 'CCT'

        if data:
            data["study_id"]          = study_id
            data["extraction_status"] = "success"
            data["raw_response"]      = raw
            results.append(data)
            print(f"  → success | confidence: {data.get('confidence')} | CCT/UCT: {data.get('conditionality')}")
        else:
            results.append({
                "study_id"         : study_id,
                "extraction_status": parse_status,
                "raw_response"     : raw
            })
            print(f"  → {parse_status}")

    except Exception as e:
        print(f"  → API error: {str(e)}")
        results.append({
            "study_id"         : study_id,
            "extraction_status": f"api_error: {str(e)}"
        })

    time.sleep(3)  # avoid rate limiting
# ── 6. Save results ────────────────────────────────────────────────────────────

df_new = pd.DataFrame(results)

if os.path.exists(OUTPUT_PATH):
    df_existing = pd.read_csv(OUTPUT_PATH)
    df_results = pd.concat([df_existing, df_new], ignore_index=True)
    # Keep only the last extraction per study
    df_results = df_results.drop_duplicates(subset="study_id", keep="last")
else:
    df_results = df_new

# Normalize conditionality values
if data:
    cond = data.get('conditionality', '')
    if isinstance(cond, str):
        cond_lower = cond.lower()
        if 'unconditional' in cond_lower or 'uct' in cond_lower:
            data['conditionality'] = 'UCT'
        elif 'conditional' in cond_lower or 'cct' in cond_lower:
            data['conditionality'] = 'CCT'
df_results.to_csv(OUTPUT_PATH, index=False)
# ── 7. Summary ─────────────────────────────────────────────────────────────────

print("\n── Summary ───────────────────────────────────")
print(f"Total processed       : {len(df_results)}")
print(f"Successful extractions: {(df_results['extraction_status'] == 'success').sum()}")
if 'conditionality' in df_results.columns:
    print(f"CCT identified        : {(df_results['conditionality'] == 'CCT').sum()}")
    print(f"UCT identified        : {(df_results['conditionality'] == 'UCT').sum()}")
print(f"Results saved to      : {OUTPUT_PATH}")