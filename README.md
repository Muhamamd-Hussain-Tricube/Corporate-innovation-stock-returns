# Corporate Innovation and Stock Returns

**Do firms with higher patent output or innovation intensity earn higher future stock returns?**

An empirical finance research project completed for **ACCT 3112: Accounting Data Management and Analytics** at the University of Hong Kong.

**Authors:** Chi Ki Fu (Niki Fu) and Chun Man Jonathan Chan

[View Research Report](https://nikianafu.github.io/Corporate-innovation-stock-returns/Corporate-innovation-stock-returns.html) · [Niki's Portfolio](https://nikianafu.github.io/) · [LinkedIn](https://www.linkedin.com/in/niki-fu/)

The knitted report is stored in this repository as `Corporate-innovation-stock-returns.html`. `index.html` redirects the project site to that file, so both the report URL and `https://nikianafu.github.io/Corporate-innovation-stock-returns/` open the same page.

## Overview

This project examines whether corporate innovation is associated with subsequent stock returns. It distinguishes patent quantity from patent intensity and citation-based measures of technological influence.

The analysis compares raw returns with market-adjusted returns, defined as individual stock returns minus the CRSP value-weighted market return. Here, “market-adjusted” does not mean returns above the risk-free rate or multi-factor risk-adjusted alpha.

## Research Questions

- Do patent counts and patent intensity predict subsequent stock returns?
- Do citation-based innovation measures show similar relationships?
- How sensitive are the findings to model specification and industry?

## Data Sources

| Source | Information | Coverage |
|---|---|---|
| WRDS US Patents | Patent grants, forward citations, and company links | 2011–2019 |
| Compustat | Assets, employees, R&D expenditure, and accounting characteristics | 2011–2019 |
| CRSP | Monthly stock returns and market capitalization | 2011–2020 |
| CRSP market index | Value-weighted market return, including distributions | 2011–2020 |

The linked accounting sample contains **48,150 firm-year observations**. The final monthly analysis panel contains **339,271 firm-month observations**. Individual tests use different samples depending on data availability.

**Licensed datasets are not included in this repository.**

## Methodology

### Innovation Measures

- Patents per 1,000 employees, using Compustat employment reported in thousands
- Patents relative to total assets
- Patents relative to R&D expenditure
- Logarithm of one plus patent count
- Citations per patent, including grant-year-normalized citations

### Empirical Design

- Match fiscal-year innovation measures to subsequent July–June holding periods.
- Form low-, middle-, and high-innovation tercile portfolios.
- Calculate value-weighted monthly returns and High–Low spreads.
- Estimate regressions controlling for size, book-to-market, industry, and fiscal year.
- Compare nested models containing patent quantity and innovative efficiency.
- Conduct bootstrap inference, sign tests, and industry robustness checks.

Regression outcomes are average monthly returns within the holding year, not compounded annual returns.

## Selected Findings

### Portfolio Sorts

Across 102 months, the reported average monthly High–Low spreads were:

| Innovation measure | Monthly High–Low spread | Reported p-value |
|---|---:|---:|
| Patents / employees | 0.54 percentage points | 0.0072 |
| Patents / assets | 0.66 percentage points | Approximately 0.0029 |
| Log patent count | 0.34 percentage points | 0.0411 |
| Patents / R&D | 0.09 percentage points | Approximately 0.664 |

Subtracting the same market benchmark from both portfolio legs leaves the High–Low spread unchanged when membership, weights, and return treatment are otherwise identical. This is not evidence that the spread is independent of market risk.

### Regression Evidence

- Patents relative to employees and assets show positive associations with subsequent returns under conventional inference.
- Log patent count shows a negative association after controls.
- In the nested raw-return model with **13,317 observations**, patents per R&D have a positive coefficient while log patent count remains negative.
- Adding quantity and efficiency increases model R-squared from **17.79% to 18.35%**.
- Coefficient directions are sensitive to the inclusion of firm size.

### Citations and Industry

Year-normalized citations per patent produce a reported positive portfolio spread of approximately **0.38 percentage points per month**, but the baseline citation regression coefficient is not statistically significant.

The patents-per-employee spread is significant in the broad “Other” industry group, but not in pharmaceuticals or semiconductors. These separate significance results do not, by themselves, establish statistically significant differences between industries.

**Overall conclusion:** The findings provide selective, specification-dependent evidence of innovation-related return predictability—not a universal innovation premium or a causal effect.

## Repository Contents

The project materials include:

- Full-report R Markdown source
- Knitted HTML report: `Corporate-innovation-stock-returns.html` (`index.html` redirects to it)
- Research-poster source and HTML output
- Data preparation and analysis scripts
- This README

Source filenames may retain their original working names.

## Reproducibility

To regenerate the report:

1. Obtain authorized access to the required source datasets.
2. Install the R packages listed in the report's setup chunk.
3. Keep `03_analysis_helpers.R` in the location expected by the report.
4. Prepare the local `innovation_project_data/clean/` and metadata files.
5. Open the full-report `.Rmd` in RStudio and select **Knit to HTML**.

GitHub Pages hosts the generated HTML; it does not execute R code.

The repository excludes licensed inputs and local package-library folders, so it cannot reproduce the analysis from a fresh download alone.

## Limitations

- Forward citations may contain information unavailable at portfolio formation unless restricted by citation date; grant-year normalization alone does not remove this potential look-ahead issue.
- Citation windows are truncated for later patent grants.
- Returns end in 2020, so the July 2020–June 2021 window for 2019 information is incomplete.
- Missing R&D and employment data reduce ratio-specific samples.
- Conventional standard errors and independent-observation bootstraps may not fully capture dependence across firms and time.
- Market subtraction is not a substitute for multi-factor risk adjustment.
- Results do not establish causation or implementable performance after trading costs.

## Authorship and Data Use

This is a jointly authored academic project. Results should be attributed to both authors; individual contributions should not be inferred from repository ownership.

Raw and cleaned licensed data, credentials, and confidential materials must not be uploaded.

## References

Data sources: WRDS US Patents, Compustat, and CRSP, accessed through Wharton Research Data Services.