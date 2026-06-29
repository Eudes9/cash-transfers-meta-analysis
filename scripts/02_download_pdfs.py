# 02_download_pdfs.py
# Automatic PDF download via Unpaywall API
# Input  : data/clean/studies_validated.csv
# Output : data/pdfs/ + data/extracted/extraction_log.csv

import pandas as pd
import requests
import os
import time

# ── 1. Configuration ───────────────────────────────────────────────────────────

EMAIL = "jeaneudes.gbada@gmail.com"  # required by Unpaywall
PDF_DIR = "data/pdfs"
LOG_PATH = "data/extracted/extraction_log.csv"

os.makedirs(PDF_DIR, exist_ok=True)

# ── 2. Load studies ────────────────────────────────────────────────────────────

df = pd.read_csv("data/clean/studies_validated.csv")
df_doi = df[df["doi"].notna()].copy()

print(f"Studies with DOI: {len(df_doi)}")

# ── 3. Unpaywall download functions ───────────────────────────────────────────

def get_pdf_url(doi, email):
    url = f"https://api.unpaywall.org/v2/{doi}?email={email}"
    try:
        r = requests.get(url, timeout=10)
        if r.status_code != 200:
            return None, "unpaywall_error"
        data = r.json()
        if data.get("best_oa_location"):
            pdf_url = data["best_oa_location"].get("url_for_pdf")
            return pdf_url, "found" if pdf_url else "no_pdf_url"
        return None, "not_open_access"
    except Exception as e:
        return None, f"error: {str(e)}"

def download_pdf(pdf_url, save_path):
    try:
        r = requests.get(pdf_url, timeout=30, stream=True)
        if r.status_code == 200:
            with open(save_path, "wb") as f:
                for chunk in r.iter_content(chunk_size=8192):
                    f.write(chunk)
            return "downloaded"
        return f"http_error_{r.status_code}"
    except Exception as e:
        return f"error: {str(e)}"

# ── 4. Main loop ───────────────────────────────────────────────────────────────

log = []

for i, row in df_doi.iterrows():
    study_id  = row["study_id"]
    doi       = row["doi"]
    save_path = os.path.join(PDF_DIR, f"{study_id}.pdf")

    print(f"[{i+1}/{len(df_doi)}] {study_id} — {doi}")

    # Skip if already downloaded
    if os.path.exists(save_path):
        print("  → already downloaded, skipping")
        log.append({"study_id": study_id, "doi": doi,
                    "status": "already_exists", "pdf_path": save_path})
        continue

    # Query Unpaywall
    pdf_url, unpaywall_status = get_pdf_url(doi, EMAIL)
    print(f"  → Unpaywall: {unpaywall_status}")

    if pdf_url:
        dl_status = download_pdf(pdf_url, save_path)
        print(f"  → Download: {dl_status}")
        log.append({
            "study_id" : study_id,
            "doi"      : doi,
            "status"   : dl_status,
            "pdf_path" : save_path if dl_status == "downloaded" else None
        })
    else:
        log.append({
            "study_id" : study_id,
            "doi"      : doi,
            "status"   : unpaywall_status,
            "pdf_path" : None
        })

    time.sleep(1)  # respect Unpaywall rate limit

# ── 5. Save log ────────────────────────────────────────────────────────────────

df_log = pd.DataFrame(log)
df_log.to_csv(LOG_PATH, index=False)

# ── Fallback : try direct URL for no_pdf_url cases ────────────────────────────

df_fallback = df[
    df["study_id"].isin(
        df_log[df_log["status"] == "no_pdf_url"]["study_id"]
    )
].copy()

print(f"\nAttempting fallback for {len(df_fallback)} studies...")

for i, row in df_fallback.iterrows():
    study_id  = row["study_id"]
    url       = row["url"]
    save_path = os.path.join(PDF_DIR, f"{study_id}.pdf")

    if pd.isna(url):
        continue

    print(f"  → Fallback URL: {study_id}")
    dl_status = download_pdf(url, save_path)
    print(f"  → {dl_status}")

    # Update log
    df_log.loc[df_log["study_id"] == study_id, "status"] = dl_status
    if dl_status == "downloaded":
        df_log.loc[df_log["study_id"] == study_id, "pdf_path"] = save_path

    time.sleep(1)

df_log.to_csv(LOG_PATH, index=False)
print(f"\nUpdated log saved to {LOG_PATH}")
# ── 6. Summary ─────────────────────────────────────────────────────────────────

print("\n── Summary ───────────────────────────────────")
print(df_log["status"].value_counts().to_string())
print(f"\nPDFs downloaded    : {(df_log['status'] == 'downloaded').sum()}")
print(f"Not open access    : {(df_log['status'] == 'not_open_access').sum()}")
print(f"Log saved to       : {LOG_PATH}")