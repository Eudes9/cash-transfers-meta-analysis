# 01_clean_3ie.R
# Nettoyage et filtrage de l'export 3ie
# Input  : data/raw/3ie_export.xlsx
# Output : data/clean/studies_validated.csv

library(readxl)
library(tidyverse)
library(janitor)
library(writexl)

# ── 1. Chargement ──────────────────────────────────────────────────────────────

df_raw <- read_xlsx("data/raw/3ie_export.xlsx")

message("Études chargées : ", nrow(df_raw))

# ── 2. Nettoyage des noms de colonnes ──────────────────────────────────────────

df <- df_raw |>
  clean_names() # "Year of publication" → year_of_publication, etc.

# ── 3. Filtrage : garder uniquement les études pertinentes ────────────────────

# 3a. Garder seulement les articles et working papers (exclure rapports non-RCT)
df_filtered <- df |>
  filter(publication_type %in% c(
    "Journal article",
    "Published working paper",
    "Unpublished working paper"
  ))

message("Après filtre publication_type : ", nrow(df_filtered))

# 3b. Exclure les études sans URL ET sans DOI valide
df_filtered <- df_filtered |>
  mutate(
    doi_clean = case_when(
      is.na(doi)                          ~ NA_character_,
      str_to_lower(doi) == "no doi"       ~ NA_character_,
      str_to_lower(doi) == "not available"~ NA_character_,
      TRUE                                ~ doi
    ),
    has_url = !is.na(url),
    has_doi = !is.na(doi_clean)
  ) |>
  filter(has_url | has_doi)

message("Après filtre URL/DOI : ", nrow(df_filtered))

# 3c. Exclure les études sans abstract
df_filtered <- df_filtered |>
  filter(!is.na(abstract))

message("Après filtre abstract : ", nrow(df_filtered))

# ── 4. Détection CCT/UCT dans l'abstract ──────────────────────────────────────
# Pré-remplissage automatique — à valider manuellement ensuite

df_filtered <- df_filtered |>
  mutate(
    conditionality_guess = case_when(
      str_detect(str_to_lower(abstract), "conditional cash")            ~ "CCT",
      str_detect(str_to_lower(abstract), "unconditional cash transfer") ~ "UCT",
      str_detect(str_to_lower(abstract), "unconditional transfer")      ~ "UCT",
      str_detect(str_to_lower(abstract), "direct cash transfer")        ~ "UCT",
      str_detect(str_to_lower(abstract), "\\bCCT\\b")                   ~ "CCT",
      str_detect(str_to_lower(abstract), "\\bUCT\\b")                   ~ "UCT",
      TRUE                                                               ~ "unknown"
    )
  )

# ── 5. Sélection et renommage des colonnes finales ────────────────────────────

df_clean <- df_filtered |>
  select(
    title,
    author_name,
    year        = year_of_publication,
    pub_type    = publication_type,
    journal     = journal_name,
    doi         = doi_clean,
    url,
    abstract,
    conditionality_guess,
    study_status
  ) |>
  mutate(
    # Identifiant unique
    study_id = paste0(
      str_extract(str_to_lower(author_name), "^[a-z]+"),
      "_",
      year
    ),
    # Colonnes à remplir après extraction Claude
    effect_size      = NA_real_,
    se               = NA_real_,
    n_treatment      = NA_integer_,
    n_control        = NA_integer_,
    conditionality   = NA_character_,
    outcome_type     = NA_character_,
    transfer_amount  = NA_real_,
    pdf_path         = NA_character_,
    extraction_status = "pending"
  )

# ── 6. Résumé ─────────────────────────────────────────────────────────────────

message("\n── Résumé final ──────────────────────────────")
message("Études retenues       : ", nrow(df_clean))
message("CCT détectés          : ", sum(df_clean$conditionality_guess == "CCT"))
message("UCT détectés          : ", sum(df_clean$conditionality_guess == "UCT"))
message("Non déterminés        : ", sum(df_clean$conditionality_guess == "unknown"))
message("Avec DOI              : ", sum(!is.na(df_clean$doi)))
message("Avec URL              : ", sum(!is.na(df_clean$url)))

# ── 7. Export ─────────────────────────────────────────────────────────────────

write_csv(df_clean, "data/clean/studies_validated.csv")
message("\nFichier sauvegardé : data/clean/studies_validated.csv")