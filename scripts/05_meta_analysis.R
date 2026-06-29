# 05_meta_analysis.R
# Meta-analysis of cash transfer RCTs using metafor
# Input  : data/clean/studies_for_metafor.csv
# Output : outputs/forest_plot.png + outputs/funnel_plot.png

library(tidyverse)
library(metafor)

# ── 1. Load data ───────────────────────────────────────────────────────────────

df <- read_csv("data/clean/studies_for_metafor.csv")

message("Studies loaded: ", nrow(df))
message("CCT: ", sum(df$cct == 1, na.rm = TRUE))
message("UCT: ", sum(df$cct == 0, na.rm = TRUE))

# ── 2. Fit random-effects model ────────────────────────────────────────────────

res <- rma(
  yi   = effect_size,
  vi   = vi,
  data = df,
  method = "REML",
  slab = paste(study_id, year, sep = ", ")
)

message("\n── Overall pooled effect ─────────────────────")
print(summary(res))

# ── 3. Forest plot ─────────────────────────────────────────────────────────────

png("outputs/forest_plot.png", width = 2400, height = 1800, res = 200)

forest(
  res,
  header    = TRUE,
  xlab      = "Effect Size (SMD)",
  mlab      = "Pooled Effect (Random Effects Model)",
  col       = "steelblue",
  border    = "steelblue",
  cex       = 0.8,
  addfit    = TRUE,
  annotate  = TRUE
)

title(
  main = "Meta-Analysis of Cash Transfer Programs in Sub-Saharan Africa",
  cex.main = 1
)

dev.off()
message("Forest plot saved to outputs/forest_plot.png")

# ── 4. Funnel plot — publication bias ──────────────────────────────────────────

png("outputs/funnel_plot.png", width = 1600, height = 1400, res = 200)

funnel(
  res,
  main = "Funnel Plot — Publication Bias Assessment",
  xlab = "Effect Size (SMD)",
  col  = "steelblue",
  back = "white"
)

dev.off()
message("Funnel plot saved to outputs/funnel_plot.png")

# ── 5. Heterogeneity statistics ────────────────────────────────────────────────

message("\n── Heterogeneity ──────────────────────────────")
message("I² = ", round(res$I2, 1), "%")
message("Q  = ", round(res$QE, 2), " (df = ", res$k - 1, ", p = ", round(res$QEp, 3), ")")
message("τ² = ", round(res$tau2, 4))

# ── 6. Egger's test — publication bias ────────────────────────────────────────

egger <- regtest(res, model = "lm")
message("\n── Egger's test ───────────────────────────────")
print(egger)

# ── 7. Summary table ──────────────────────────────────────────────────────────

df_summary <- df |>
  summarise(
    n_studies    = n(),
    n_cct        = sum(cct == 1, na.rm = TRUE),
    n_uct        = sum(cct == 0, na.rm = TRUE),
    mean_effect  = round(mean(effect_size, na.rm = TRUE), 3),
    pooled_effect = round(res$b[1], 3),
    pooled_se    = round(res$se, 3),
    I2           = round(res$I2, 1),
    p_value      = round(res$pval, 3)
  )

message("\n── Summary table ──────────────────────────────")
print(df_summary)

write_csv(df_summary, "outputs/meta_analysis_summary.csv")
message("Summary saved to outputs/meta_analysis_summary.csv")