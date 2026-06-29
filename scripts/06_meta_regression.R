# 06_meta_regression.R
# Meta-regression: Does conditionality moderate cash transfer effects?
# Input  : data/clean/studies_for_metafor.csv
# Output : outputs/forest_plot_by_conditionality.png
#          outputs/meta_regression_results.csv

library(tidyverse)
library(metafor)

# ── 1. Load data ───────────────────────────────────────────────────────────────

df <- read_csv("data/clean/studies_for_metafor.csv")

# Keep only studies with known conditionality
df_reg <- df |>
  filter(!is.na(cct)) |>
  mutate(cct = as.numeric(cct))

message("Studies with known conditionality: ", nrow(df_reg))
message("CCT: ", sum(df_reg$cct == 1))
message("UCT: ", sum(df_reg$cct == 0))

# ── 2. Meta-regression — primary moderator: conditionality ────────────────────

res_mod <- rma(
  yi   = effect_size,
  vi   = vi,
  mods = ~ cct,
  data = df_reg,
  method = "REML",
  slab  = paste(study_id, year, sep = ", ")
)

message("\n── Meta-regression: CCT vs UCT ───────────────")
print(summary(res_mod))

# ── 3. Subgroup analysis: CCT vs UCT separately ───────────────────────────────

res_cct <- rma(
  yi   = effect_size,
  vi   = vi,
  data = df_reg |> filter(cct == 1),
  method = "REML",
  slab  = paste(study_id, year, sep = ", ")
)

res_uct <- rma(
  yi   = effect_size,
  vi   = vi,
  data = df_reg |> filter(cct == 0),
  method = "REML",
  slab  = paste(study_id, year, sep = ", ")
)

message("\n── CCT subgroup ───────────────────────────────")
message("Pooled effect: ", round(res_cct$b[1], 3),
        " (SE = ", round(res_cct$se, 3),
        ", p = ", round(res_cct$pval, 3), ")")
message("I² = ", round(res_cct$I2, 1), "%")

message("\n── UCT subgroup ───────────────────────────────")
message("Pooled effect: ", round(res_uct$b[1], 3),
        " (SE = ", round(res_uct$se, 3),
        ", p = ", round(res_uct$pval, 3), ")")
message("I² = ", round(res_uct$I2, 1), "%")

# ── 4. Forest plot by conditionality ──────────────────────────────────────────

png("outputs/forest_plot_by_conditionality.png",
    width = 2800, height = 2200, res = 200)

# Order by conditionality then effect size
df_ordered <- df_reg |>
  arrange(cct, effect_size)

res_ordered <- rma(
  yi   = effect_size,
  vi   = vi,
  data = df_ordered,
  method = "REML",
  slab  = paste(
    ifelse(df_ordered$cct == 1, "[CCT]", "[UCT]"),
    df_ordered$study_id,
    df_ordered$year,
    sep = " "
  )
)

forest(
  res_ordered,
  header   = TRUE,
  xlab     = "Effect Size (SMD)",
  mlab     = "Overall Pooled Effect",
  col      = ifelse(df_ordered$cct == 1, "#E15759", "#4E79A7"),
  border   = ifelse(df_ordered$cct == 1, "#E15759", "#4E79A7"),
  cex      = 0.8,
  addfit   = TRUE,
  annotate = TRUE
)

title(
  main = "Cash Transfer Effects by Conditionality (CCT vs UCT)",
  cex.main = 1
)

legend("bottomleft",
       legend = c("CCT (Conditional)", "UCT (Unconditional)"),
       fill   = c("#E15759", "#4E79A7"),
       cex    = 0.8,
       bty    = "n"
)

dev.off()
message("Forest plot by conditionality saved")

# ── 5. Extended meta-regression with moderators ───────────────────────────────

res_full <- rma(
  yi   = effect_size,
  vi   = vi,
  mods = ~ cct + transfer_amount_usd + transfer_duration_months,
  data = df_reg,
  method = "REML"
)

message("\n── Extended meta-regression ───────────────────")
print(summary(res_full))

# ── 6. Export results ──────────────────────────────────────────────────────────

df_results <- tibble(
  model              = c("Overall", "CCT only", "UCT only", "CCT vs UCT"),
  n_studies          = c(nrow(df_reg),
                         sum(df_reg$cct == 1),
                         sum(df_reg$cct == 0),
                         nrow(df_reg)),
  pooled_effect      = c(round(res_mod$b[1], 3),
                         round(res_cct$b[1], 3),
                         round(res_uct$b[1], 3),
                         NA),
  se                 = c(round(res_mod$se[1], 3),
                         round(res_cct$se, 3),
                         round(res_uct$se, 3),
                         NA),
  p_value            = c(round(res_mod$pval[1], 3),
                         round(res_cct$pval, 3),
                         round(res_uct$pval, 3),
                         round(res_mod$pval[2], 3)),
  I2                 = c(round(res_mod$I2, 1),
                         round(res_cct$I2, 1),
                         round(res_uct$I2, 1),
                         NA),
  cct_moderator_coef = c(NA, NA, NA,
                         round(res_mod$b[2], 3)),
  cct_moderator_p    = c(NA, NA, NA,
                         round(res_mod$pval[2], 3))
)

write_csv(df_results, "outputs/meta_regression_results.csv")
message("\nResults saved to outputs/meta_regression_results.csv")