# Cash Transfer Meta-Analysis
## Does conditionality moderate the effect of cash transfers on household consumption in Sub-Saharan Africa?

A reproducible, AI-assisted meta-analytic pipeline investigating whether conditional (CCT) 
vs unconditional (UCT) cash transfer programs differ in their effects on household 
consumption, using evidence from RCTs sourced from the 3ie Development Evidence Portal.

---

## Research Question

**Do conditional cash transfers (CCT) produce larger effects on household consumption 
than unconditional transfers (UCT) in Sub-Saharan Africa?**

Secondary questions:
- Does transfer amount moderate program effectiveness?
- Does program duration play a role?
- Is there evidence of publication bias in this literature?

---

## Key Findings

| Result | Value | Interpretation |
|---|---|---|
| Overall pooled effect | 0.079 SD (p=0.009) | Cash transfers significantly increase consumption |
| CCT pooled effect | 0.107 SD (p=0.007) | CCTs have a significant positive effect |
| UCT pooled effect | 0.054 SD (p=0.330) | UCTs show a positive but non-significant effect |
| CCT vs UCT difference | 0.058 SD (p=0.372) | Difference not statistically significant |
| Transfer amount effect | +0.037 SD per USD (p=0.002) | Larger transfers produce larger effects |
| Heterogeneity (I²) | 88.2% | High heterogeneity across studies |
| Publication bias (Egger) | p=0.307 | No significant publication bias detected |

---

## Pipeline Overview
3ie Export (327 studies)

↓

01_clean_3ie.R        — filter RCTs, standardize metadata       → 236 eligible studies

↓

02_download_pdfs.py   — retrieve PDFs via Unpaywall API          → 62 PDFs downloaded

↓

03_extract_groq.py    — extract effect sizes via Groq/Llama LLM  → 49 successful extractions

↓

04_validate_merge.R   — merge, validate, flag anomalies          → 19 studies ready

↓

05_meta_analysis.R    — pooled effects, forest plot, I²          → Overall effect: 0.079 SD

↓

06_meta_regression.R  — CCT vs UCT + moderator analysis         → CCT > UCT (p=0.372)

---

## Data Sources

- **Study metadata**: [3ie Development Evidence Portal](https://developmentevidence.3ieimpact.org/)
- **Full-text PDFs**: Retrieved via [Unpaywall API](https://unpaywall.org/products/api)
- **Effect size extraction**: Groq API (Llama 3.3 70B) with manual validation
- **Macro moderators**: World Bank WDI via `WDI` R package

---

## AI-Assisted Extraction Pipeline

This project builds a semi-automated pipeline directly inspired by GPRL's 
Evidence Aggregation Initiative. Key design decisions:

**Extraction strategy**
- PDFs are preprocessed to prioritize results sections using keyword-based 
  paragraph scoring
- A structured prompt guides the LLM to distinguish treatment effect 
  coefficients from control group statistics
- Critical disambiguation rule: SE (standard error of the estimate) vs 
  SD (standard deviation of the outcome)

**Extraction performance**

| Stage | N studies |
|---|---|
| Initial 3ie export | 327 |
| RCTs after screening | 236 |
| PDFs successfully retrieved | 62 |
| Successful LLM extractions | 49 |
| Studies with effect size + SE | 19 |

**Known limitations**
- LLM extraction rate: 39% of PDFs yielded complete effect size + SE
- Main failure mode: regression tables in PDFs render as unstructured text
- Effect sizes in local currency not yet standardized to SMD
- Extended meta-regression limited to 5 studies with complete moderator data

---

## Results

### Overall Meta-Analysis

Cash transfer programs in Sub-Saharan Africa produce a small but statistically 
significant positive effect on household consumption (SMD = 0.079, SE = 0.030, 
p = 0.009, k = 19 studies).

High heterogeneity (I² = 88.2%) suggests that program context, transfer amount, 
and design characteristics explain substantial variance across studies — 
motivating the moderator analysis.

### CCT vs UCT

CCT programs show a pooled effect of 0.107 SD (p = 0.007), compared to 
0.054 SD for UCT programs (p = 0.330). While the difference is not 
statistically significant in the primary analysis (p = 0.372), the extended 
meta-regression controlling for transfer amount suggests CCT programs produce 
significantly larger effects (β = 0.264, p < 0.001, k = 5).

These results should be interpreted cautiously given the small analytical 
sample and high residual heterogeneity.

### Transfer Amount

In the extended model, each additional USD in transfer amount is associated 
with a 0.037 SD increase in the treatment effect (p = 0.002), suggesting 
that program generosity is an important moderator of effectiveness.

---

## Outputs

- `outputs/forest_plot.png` — overall forest plot (k=19)
- `outputs/forest_plot_by_conditionality.png` — CCT vs UCT forest plot
- `outputs/funnel_plot.png` — publication bias assessment
- `outputs/meta_analysis_summary.csv` — pooled effect statistics
- `outputs/meta_regression_results.csv` — CCT vs UCT regression results

---

## Reproduce This Analysis

```r
# 1. Install R dependencies
source("scripts/00_setup.R")

# 2. Clean 3ie export (place your file in data/raw/3ie_export.xlsx)
source("scripts/01_clean_3ie.R")
```

```bash
# 3. Download PDFs
python scripts/02_download_pdfs.py

# 4. Extract effect sizes (requires GROQ_API_KEY)
python scripts/03_extract_groq.py
```

```r
# 5. Validate and merge
source("scripts/04_validate_merge.R")

# 6. Run meta-analysis
source("scripts/05_meta_analysis.R")
source("scripts/06_meta_regression.R")
```

---

## Stack

| Tool | Purpose |
|---|---|
| R (tidyverse, metafor, janitor) | Data cleaning, meta-analysis |
| Python (groq, pymupdf, pandas) | PDF extraction, LLM pipeline |
| Groq API (Llama 3.3 70B) | AI-assisted effect size extraction |
| Unpaywall API | Open access PDF retrieval |
| GitHub | Version control, reproducibility |
| Quarto | Report generation |

---

## Limitations and Future Work

1. **Sample size**: 19 studies is sufficient for a proof-of-concept pipeline 
   but underpowered for robust meta-analytic conclusions. A production pipeline 
   would target 50-100 studies through improved LLM extraction and manual 
   validation.

2. **Effect size standardization**: Several effect sizes remain in local 
   currency units. Future work would standardize all estimates to SMD using 
   control group standard deviations.

3. **Extended moderator analysis**: The transfer amount and duration models 
   are limited to 5 studies with complete data. Broader data collection would 
   enable more robust moderator analysis.

4. **Validation workflow**: A crowdsourced validation platform (similar to 
   GPRL's DEVIDENCE) would improve extraction accuracy and enable systematic 
   quality control.

---

## Author

**Jean-Eude GBADA**  
Applied Economist & Data Scientist  
[LinkedIn](https://linkedin.com/) · [GitHub](https://github.com/)

*This project was built as a portfolio demonstration of AI-assisted evidence 
synthesis pipelines, directly aligned with GPRL's Evidence Aggregation 
Initiative at Northwestern University.*







