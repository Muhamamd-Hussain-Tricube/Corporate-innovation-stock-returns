# Cleaning steps A–I: build firm-year innovation panel and monthly analysis panel.
# Saves intermediate RDS files under innovation_project_data/clean/

.libPaths(c(
  "/Users/hussain/Desktop/code/niki_report/.Rlib",
  .libPaths()
))

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
})

project_dir <- paste0(
  "/Users/hussain/Desktop/code/niki_report/ACCT3112 Group Project/",
  "Idea 0. Patents as innovation /innovation_project_data"
)
raw_dir <- file.path(project_dir, "raw")
clean_dir <- file.path(project_dir, "clean")
metadata_dir <- file.path(project_dir, "metadata")
dir.create(clean_dir, recursive = TRUE, showWarnings = FALSE)

normalize_gvkey <- function(x) {
  x <- trimws(as.character(x))
  bad <- !is.na(x) & !grepl("^[0-9]{1,6}$", x)
  if (any(bad)) stop("Unexpected GVKEY format.")
  ifelse(is.na(x), NA_character_, sprintf("%06d", as.integer(x)))
}

winsorize_vec <- function(x, p_low = 0.01, p_high = 0.99) {
  if (all(is.na(x))) return(x)
  qs <- quantile(x, probs = c(p_low, p_high), na.rm = TRUE, names = FALSE, type = 7)
  pmin(pmax(x, qs[1]), qs[2])
}

cat("=== A. Compustat firm-year + emp ===\n")

compustat_firm_year <- readRDS(
  file.path(clean_dir, "compustat_firm_year_2011_2019.rds")
) %>%
  mutate(
    gvkey = normalize_gvkey(gvkey),
    datadate = as.Date(datadate),
    fyear = as.integer(fyear)
  )

emp_raw <- readRDS(file.path(raw_dir, "compustat_emp_txditc_2011_2019.rds")) %>%
  mutate(
    gvkey = normalize_gvkey(gvkey),
    datadate = as.Date(datadate),
    fyear = as.integer(fyear)
  ) %>%
  group_by(gvkey, fyear) %>%
  filter(datadate == max(datadate)) %>%
  ungroup() %>%
  distinct(gvkey, fyear, .keep_all = TRUE) %>%
  select(gvkey, fyear, emp, txditc, ceq_emp = ceq)

compustat_firm_year <- compustat_firm_year %>%
  left_join(emp_raw, by = c("gvkey", "fyear")) %>%
  mutate(
    book_equity = coalesce(ceq, ceq_emp) + coalesce(txditc, 0)
  )

cat("Compustat firm-years:", nrow(compustat_firm_year), "\n")
cat("Missing emp:", sum(is.na(compustat_firm_year$emp)), "\n")
cat("Missing xrd:", sum(is.na(compustat_firm_year$xrd)), "\n")

cat("=== B. Unique Compustat-CRSP links ===\n")

mapping <- readRDS(
  file.path(clean_dir, "compustat_crsp_mapping_2011_2019.rds")
) %>%
  mutate(
    gvkey = normalize_gvkey(gvkey),
    fyear = as.integer(fyear),
    permno = as.integer(permno)
  )

linked_firm_years <- mapping %>%
  filter(crsp_link_status == "Unique date-valid link", !is.na(permno)) %>%
  select(gvkey, fyear, permno, crsp_link_status, n_candidate_permnos)

comp_linked <- compustat_firm_year %>%
  inner_join(linked_firm_years, by = c("gvkey", "fyear"))

cat(
  "Firm-years with unique CRSP link:",
  nrow(comp_linked),
  "of",
  nrow(compustat_firm_year),
  "\n"
)

flow_a <- data.frame(
  step = c(
    "Compustat firm-years 2011-2019",
    "Unique Compustat-CRSP link"
  ),
  n = c(nrow(compustat_firm_year), nrow(comp_linked))
)

cat("=== C. CRSP monthly cleaning + market excess ===\n")

crsp_monthly <- bind_rows(
  readRDS(file.path(raw_dir, "crsp_monthly_2011_2019.rds")),
  readRDS(file.path(raw_dir, "crsp_monthly_2020.rds"))
) %>%
  mutate(
    permno = as.integer(permno),
    date = as.Date(date),
    ret = as.numeric(ret),
    prc = as.numeric(prc),
    shrout = as.numeric(shrout),
    yyyymm = as.integer(format(date, "%Y%m")),
    year = as.integer(format(date, "%Y")),
    month = as.integer(format(date, "%m"))
  )

names_hist <- readRDS(file.path(raw_dir, "crsp_security_names_2011_2019.rds")) %>%
  mutate(
    permno = as.integer(permno),
    namedt = as.Date(namedt),
    nameendt = as.Date(coalesce(as.Date(nameendt), as.Date("2100-12-31")))
  )

# Attach share code valid on month-end date
crsp_with_names <- crsp_monthly %>%
  inner_join(
    names_hist %>% select(permno, namedt, nameendt, shrcd, exchcd),
    by = "permno",
    relationship = "many-to-many"
  ) %>%
  filter(date >= namedt, date <= nameendt) %>%
  select(-namedt, -nameendt)

# If multiple name rows overlap, keep one (prefer most recent namedt already filtered)
crsp_with_names <- crsp_with_names %>%
  distinct(permno, date, .keep_all = TRUE)

msi <- readRDS(file.path(raw_dir, "crsp_msi_2011_2020.rds")) %>%
  mutate(
    date = as.Date(date),
    yyyymm = as.integer(format(date, "%Y%m")),
    vwretd = as.numeric(vwretd)
  ) %>%
  select(yyyymm, vwretd)

crsp_clean <- crsp_with_names %>%
  filter(shrcd %in% c(10L, 11L)) %>%
  filter(!is.na(ret), is.finite(ret)) %>%
  mutate(
    mktcap = abs(prc) * shrout # shrout in thousands; relative weights OK
  ) %>%
  filter(!is.na(mktcap), mktcap > 0) %>%
  left_join(msi, by = "yyyymm") %>%
  mutate(
    excess_ret = ret - vwretd
  )

cat("CRSP clean firm-months:", nrow(crsp_clean), "\n")
saveRDS(crsp_clean, file.path(clean_dir, "crsp_monthly_clean.rds"))

flow_c <- data.frame(
  step = c(
    "CRSP monthly raw (2011-2020)",
    "Common shares + valid ret + mktcap"
  ),
  n = c(nrow(crsp_monthly), nrow(crsp_clean))
)

cat("=== D/E. Patent meta + GVKEY links ===\n")

patents_meta <- readRDS(file.path(raw_dir, "patents_meta_2011_2019.rds")) %>%
  mutate(
    patnum = trimws(as.character(patnum)),
    grantdate = as.Date(grantdate),
    appldate = as.Date(appldate),
    forward_cites = as.numeric(forward_cites),
    backward_cites = as.numeric(backward_cites),
    grant_year = as.integer(format(grantdate, "%Y")),
    grant_lag = as.numeric(grantdate - appldate)
  ) %>%
  filter(!is.na(patnum), !is.na(grantdate)) %>%
  mutate(grant_lag = ifelse(!is.na(grant_lag) & grant_lag >= 0, grant_lag, NA_real_))

# One row per patent: keep first after sorting by patnum
n_meta_before <- nrow(patents_meta)
patents_meta <- patents_meta %>%
  arrange(patnum) %>%
  distinct(patnum, .keep_all = TRUE)
cat(
  "Patent meta unique patnums:",
  nrow(patents_meta),
  "(dropped",
  n_meta_before - nrow(patents_meta),
  "dup rows)\n"
)

patent_links <- readRDS(file.path(raw_dir, "patent_gvkey_links_2011_2019.rds")) %>%
  mutate(
    patnum = trimws(as.character(patnum)),
    # Prefer numeric GVKEY when character form is scientific notation (e.g. "1.42E6")
    gvkey_chr = trimws(as.character(gvkey)),
    gvkey = {
      ok <- !is.na(gvkey_chr) & grepl("^[0-9]{1,6}$", gvkey_chr)
      out <- rep(NA_character_, length(gvkey_chr))
      out[ok] <- sprintf("%06d", as.integer(gvkey_chr[ok]))
      need_num <- !ok & !is.na(gvkey_numeric)
      out[need_num] <- sprintf("%06d", as.integer(gvkey_numeric[need_num]))
      out
    },
    wrds_score = as.numeric(wrds_score),
    initial_assign = trimws(as.character(initial_assign))
  ) %>%
  select(-gvkey_chr) %>%
  filter(!is.na(gvkey), !is.na(patnum))

# Resolve multi-GVKEY patents: prefer higher wrds_score, then initial_assign
n_link_before <- nrow(patent_links)
multi_before <- patent_links %>%
  count(patnum) %>%
  filter(n > 1L) %>%
  nrow()

patent_links_resolved <- patent_links %>%
  arrange(
    patnum,
    desc(coalesce(wrds_score, -Inf)),
    desc(initial_assign == "Y")
  ) %>%
  distinct(patnum, .keep_all = TRUE)

cat(
  "Patent links: resolved",
  multi_before,
  "multi-GVKEY patents; kept",
  nrow(patent_links_resolved),
  "of",
  n_link_before,
  "link rows\n"
)

patents_linked <- patents_meta %>%
  inner_join(
    patent_links_resolved %>% select(patnum, gvkey, wrds_score, initial_assign),
    by = "patnum"
  )

cat("Patents with GVKEY:", nrow(patents_linked), "\n")

cat("=== F. Firm-grant-year aggregates ===\n")

firm_year_patents <- patents_linked %>%
  group_by(gvkey, grant_year) %>%
  summarise(
    n_patents = n_distinct(patnum),
    sum_forward_cites = sum(coalesce(forward_cites, 0), na.rm = TRUE),
    mean_grant_lag = mean(grant_lag, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  mutate(
    cites_per_patent = ifelse(
      n_patents > 0,
      sum_forward_cites / n_patents,
      NA_real_
    )
  )

# Year-normalize citations: divide by grant-year mean cites_per_patent among patenting firms
year_cite_norm <- firm_year_patents %>%
  group_by(grant_year) %>%
  summarise(mean_cites = mean(cites_per_patent, na.rm = TRUE), .groups = "drop")

firm_year_patents <- firm_year_patents %>%
  left_join(year_cite_norm, by = "grant_year") %>%
  mutate(
    cites_per_patent_norm = ifelse(
      mean_cites > 0,
      cites_per_patent / mean_cites,
      NA_real_
    )
  ) %>%
  select(-mean_cites)

saveRDS(firm_year_patents, file.path(clean_dir, "firm_year_innovation.rds"))
cat("Firm-grant-years with patents:", nrow(firm_year_patents), "\n")

cat("=== G. Merge firm-year panel + lag rule ===\n")

# Match patents by grant_year == fyear; non-patenters get zeros
firm_year_panel <- comp_linked %>%
  left_join(
    firm_year_patents,
    by = c("gvkey" = "gvkey", "fyear" = "grant_year")
  ) %>%
  mutate(
    n_patents = coalesce(n_patents, 0L),
    sum_forward_cites = coalesce(sum_forward_cites, 0),
    cites_per_patent = ifelse(n_patents > 0, cites_per_patent, 0),
    cites_per_patent_norm = ifelse(n_patents > 0, cites_per_patent_norm, 0),
    has_patent = n_patents > 0,
    industry_group = case_when(
      !is.na(sich) & sich >= 2830 & sich <= 2836 ~ "Pharma",
      !is.na(sich) & sich == 3674 ~ "Semiconductors",
      TRUE ~ "Other"
    )
  )

# Standardization H (ratios; missing denominators stay NA)
firm_year_panel <- firm_year_panel %>%
  mutate(
    patents_per_emp = ifelse(!is.na(emp) & emp > 0, n_patents / emp, NA_real_),
    patents_per_rd = ifelse(!is.na(xrd) & xrd > 0, n_patents / xrd, NA_real_),
    patents_per_at = ifelse(!is.na(at) & at > 0, n_patents / at, NA_real_),
    rd_per_at = ifelse(!is.na(xrd) & !is.na(at) & at > 0, xrd / at, NA_real_),
    log_patents = log1p(n_patents),
    log_patents_per_emp = ifelse(!is.na(patents_per_emp), log1p(patents_per_emp), NA_real_),
    log_patents_per_rd = ifelse(!is.na(patents_per_rd), log1p(patents_per_rd), NA_real_),
    log_patents_per_at = ifelse(!is.na(patents_per_at), log1p(patents_per_at), NA_real_)
  )

# Winsorize intensity measures within fiscal year
intensity_vars <- c(
  "patents_per_emp", "patents_per_rd", "patents_per_at",
  "cites_per_patent", "cites_per_patent_norm", "rd_per_at"
)

firm_year_panel <- firm_year_panel %>%
  group_by(fyear) %>%
  mutate(across(all_of(intensity_vars), winsorize_vec)) %>%
  ungroup()

# Portfolio formation year: use fyear t info from July t+1 through June t+2
firm_year_panel <- firm_year_panel %>%
  mutate(
    form_year = fyear + 1L # June/July of form_year uses fyear accounting/patents
  )

saveRDS(firm_year_panel, file.path(clean_dir, "firm_year_panel.rds"))
cat("Firm-year panel rows:", nrow(firm_year_panel), "\n")
cat("Patenting firm-years:", sum(firm_year_panel$has_patent), "\n")

cat("=== G/I. Monthly analysis panel with lag ===\n")

# For each firm-year observation, attach monthly returns from July(form_year) to June(form_year+1)
# form_year = fyear + 1, so holding period is July(fyear+1) ... June(fyear+2)

monthly_panel <- firm_year_panel %>%
  select(
    gvkey, fyear, form_year, permno, conm, sich, industry_group,
    at, xrd, emp, sale, ceq, book_equity, ni, oibdp,
    n_patents, sum_forward_cites, cites_per_patent, cites_per_patent_norm,
    has_patent, patents_per_emp, patents_per_rd, patents_per_at, rd_per_at,
    log_patents, log_patents_per_emp, log_patents_per_rd, log_patents_per_at
  ) %>%
  mutate(
    hold_start = as.Date(sprintf("%d-07-01", form_year)),
    hold_end = as.Date(sprintf("%d-06-30", form_year + 1L))
  ) %>%
  inner_join(
    crsp_clean %>%
      select(permno, date, yyyymm, year, month, ret, excess_ret, mktcap, vwretd, shrcd, exchcd),
    by = "permno",
    relationship = "many-to-many"
  ) %>%
  filter(date >= hold_start, date <= hold_end)

# Winsorize returns within calendar month
monthly_panel <- monthly_panel %>%
  group_by(yyyymm) %>%
  mutate(
    ret_w = winsorize_vec(ret),
    excess_ret_w = winsorize_vec(excess_ret)
  ) %>%
  ungroup() %>%
  mutate(
    log_mktcap = log(mktcap),
    bm = ifelse(
      !is.na(book_equity) & mktcap > 0,
      book_equity / (mktcap / 1000), # rough scale; relative ranking matters
      NA_real_
    )
  )

# Lagged size for sorts: use mktcap at June of form_year (end of June before holding starts)
june_caps <- crsp_clean %>%
  filter(month == 6L) %>%
  select(permno, form_year = year, mktcap_june = mktcap)

monthly_panel <- monthly_panel %>%
  left_join(june_caps, by = c("permno", "form_year"))

saveRDS(monthly_panel, file.path(clean_dir, "analysis_panel.rds"))
cat("Monthly analysis panel rows:", nrow(monthly_panel), "\n")
cat(
  "Unique firms:",
  n_distinct(monthly_panel$gvkey),
  " months:",
  n_distinct(monthly_panel$yyyymm),
  "\n"
)

# Sample flow table
flow <- bind_rows(
  flow_a,
  flow_c,
  data.frame(
    step = c(
      "Firm-years after patent merge (unique link)",
      "Firm-years with emp > 0 (for patents/emp)",
      "Firm-years with xrd > 0 (for patents/R&D)",
      "Firm-years with at > 0 (for patents/assets)",
      "Monthly panel firm-months (Jul t+1 to Jun t+2)"
    ),
    n = c(
      nrow(firm_year_panel),
      sum(!is.na(firm_year_panel$patents_per_emp)),
      sum(!is.na(firm_year_panel$patents_per_rd)),
      sum(!is.na(firm_year_panel$patents_per_at)),
      nrow(monthly_panel)
    )
  )
)
print(flow)
write.csv(flow, file.path(metadata_dir, "sample_flow_table.csv"), row.names = FALSE)

# Quick summary for metadata
summary_stats <- firm_year_panel %>%
  summarise(
    firm_years = n(),
    firms = n_distinct(gvkey),
    pct_patenting = mean(has_patent),
    mean_patents = mean(n_patents),
    median_patents = median(n_patents),
    mean_pat_emp = mean(patents_per_emp, na.rm = TRUE),
    mean_pat_rd = mean(patents_per_rd, na.rm = TRUE),
    mean_pat_at = mean(patents_per_at, na.rm = TRUE)
  )
print(summary_stats)
saveRDS(summary_stats, file.path(metadata_dir, "firm_year_summary.rds"))

cat("\nCleaning complete. Outputs in:", clean_dir, "\n")
