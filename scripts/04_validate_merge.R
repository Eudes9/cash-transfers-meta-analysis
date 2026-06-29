# 04_validate_merge.R
# Merge 3ie metadata with Groq extractions, validate, and prepare for metafor
# Input  : data/clean/studies_validated.csv + data/extracted/llm_extractions.csv
# Output : data/clean/studies_for_metafor.csv

library(tidyverse)
library(janitor)

# ── 1. Load data ───────────────────────────────────────────────────────────────

df_3ie <- read_csv("data/clean/studies_validated.csv")
df_llm <- read_csv("data/extracted/llm_extractions.csv")

message("3ie studies     : ", nrow(df_3ie))
message("LLM extractions : ", nrow(df_llm))

# ── 2. Keep only successful extractions ────────────────────────────────────────

df_llm_clean <- df_llm |>
  filter(extraction_status == "success") |>
  select(
    study_id, conditionality, outcome_type, outcome_label,
    effect_size, se, se_source, n_treatment, n_control,
    transfer_amount_usd, transfer_duration_months,
    recipient_gender, urban_rural, country, estimator,
    confidence, confidence_note
  )

message("Successful extractions: ", nrow(df_llm_clean))

# ── 3. Merge with 3ie metadata ─────────────────────────────────────────────────

df_merged <- df_llm_clean |>
  left_join(
    df_3ie |> select(study_id, title, author_name, year, journal, url, abstract),
    by = "study_id"
  )

message("After merge     : ", nrow(df_merged))

# ── 4. Validation — flag anomalies ─────────────────────────────────────────────

df_merged <- df_merged |>
  mutate(
    flag = case_when(
      is.na(effect_size)                        ~ "missing_effect_size",
      is.na(se)                                 ~ "missing_se",
      se <= 0                                   ~ "invalid_se",
      abs(effect_size) > 5                      ~ "extreme_effect_size",
      !conditionality %in% c("CCT","UCT","unclear","unknown") ~ "invalid_conditionality",
      confidence == "low"                       ~ "low_confidence",
      TRUE                                      ~ "ok"
    )
  )

# ── 5. Summary of flags ────────────────────────────────────────────────────────

message("\n── Validation flags ──────────────────────────")
print(table(df_merged$flag))

message("\n── Conditionality ────────────────────────────")
print(table(df_merged$conditionality))

message("\n── Confidence ────────────────────────────────")
print(table(df_merged$confidence))

# ── 6. Prepare final dataset for metafor ──────────────────────────────────────

df_metafor <- df_merged |>
  filter(flag %in% c("ok", "low_confidence")) |>
  filter(!is.na(effect_size) & !is.na(se)) |>
  mutate(
    # Compute variance for metafor
    vi = se^2,
    # Recode conditionality as binary
    cct = case_when(
      conditionality == "CCT" ~ 1,
      conditionality == "UCT" ~ 0,
      TRUE                    ~ NA_real_
    )
  ) |>
  select(
    study_id, title, author_name, year, country,
    conditionality, cct, outcome_type,
    effect_size, se, vi,
    n_treatment, n_control,
    transfer_amount_usd, transfer_duration_months,
    recipient_gender, urban_rural,
    estimator, confidence, flag
  )

message("\n── Final dataset for metafor ─────────────────")
message("Studies ready for meta-analysis : ", nrow(df_metafor))
message("CCT studies                     : ", sum(df_metafor$cct == 1, na.rm = TRUE))
message("UCT studies                     : ", sum(df_metafor$cct == 0, na.rm = TRUE))

# ── 7. Export ──────────────────────────────────────────────────────────────────

write_csv(df_merged,   "data/clean/studies_validated_merged.csv")
write_csv(df_metafor,  "data/clean/studies_for_metafor.csv")

message("\nFiles saved:")
message("  → data/clean/studies_validated_merged.csv")
message("  → data/clean/studies_for_metafor.csv")