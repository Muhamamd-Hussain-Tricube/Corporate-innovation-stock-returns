# Download missing fields for Corporate Innovation analysis:
# - Compustat emp, txditc
# - CRSP monthly market index (vwretd)
# - Optional CRSP monthly returns for 2020
#
# Credentials: set WRDS_USER and WRDS_PASSWORD in the environment.
# Never hard-code passwords in this file.

.libPaths(c(
  "/Users/hussain/Desktop/code/niki_report/.Rlib",
  .libPaths()
))

library(DBI)
library(RPostgres)
library(dplyr)

project_dir <- paste0(
  "/Users/hussain/Desktop/code/niki_report/ACCT3112 Group Project/",
  "Idea 0. Patents as innovation /innovation_project_data"
)
raw_dir <- file.path(project_dir, "raw")
metadata_dir <- file.path(project_dir, "metadata")
dir.create(raw_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(metadata_dir, recursive = TRUE, showWarnings = FALSE)

wrds_user <- Sys.getenv("WRDS_USER", unset = "")
wrds_pass <- Sys.getenv("WRDS_PASSWORD", unset = "")
if (!nzchar(wrds_user) || !nzchar(wrds_pass)) {
  stop("Set WRDS_USER and WRDS_PASSWORD environment variables before running.")
}

cat("Connecting to WRDS as", wrds_user, "...\n")
flush.console()

wrds <- dbConnect(
  Postgres(),
  host = "wrds-pgdata.wharton.upenn.edu",
  port = 9737,
  sslmode = "require",
  dbname = "wrds",
  user = wrds_user,
  password = wrds_pass,
  connect_timeout = 60
)

on.exit(try(dbDisconnect(wrds), silent = TRUE), add = TRUE)

cat("WRDS connection OK:\n")
print(dbGetQuery(wrds, "SELECT current_date AS server_date"))

# ---------------------------------------------------------------------------
# 1. Compustat emp + txditc for 2011-2019
# ---------------------------------------------------------------------------
emp_path <- file.path(raw_dir, "compustat_emp_txditc_2011_2019.rds")
if (file.exists(emp_path)) {
  cat("Already exists:", emp_path, "\n")
} else {
  cat("Downloading Compustat emp / txditc...\n")
  flush.console()
  compustat_emp <- dbGetQuery(
    wrds,
    "
    SELECT gvkey, datadate, fyear, emp, txditc, ceq
    FROM comp.funda
    WHERE fyear BETWEEN 2011 AND 2019
      AND indfmt = 'INDL'
      AND datafmt = 'STD'
      AND popsrc = 'D'
      AND consol = 'C'
    "
  )
  saveRDS(compustat_emp, emp_path)
  cat("Saved", nrow(compustat_emp), "rows to", emp_path, "\n")
}

# ---------------------------------------------------------------------------
# 2. CRSP monthly market index returns
# ---------------------------------------------------------------------------
msi_path <- file.path(raw_dir, "crsp_msi_2011_2020.rds")
if (file.exists(msi_path)) {
  cat("Already exists:", msi_path, "\n")
} else {
  cat("Downloading CRSP monthly index...\n")
  flush.console()
  msi <- tryCatch(
    dbGetQuery(
      wrds,
      "
      SELECT date, vwretd, ewretd, sprtrn
      FROM crsp.msi
      WHERE date >= DATE '2011-01-01'
        AND date < DATE '2021-01-01'
      "
    ),
    error = function(e) {
      message("crsp.msi failed: ", conditionMessage(e))
      NULL
    }
  )

  if (is.null(msi) || !nrow(msi)) {
    msi <- dbGetQuery(
      wrds,
      "
      SELECT date, vwretd, ewretd
      FROM crsp.mthidx
      WHERE date >= DATE '2011-01-01'
        AND date < DATE '2021-01-01'
      "
    )
  }

  saveRDS(msi, msi_path)
  cat("Saved", nrow(msi), "rows to", msi_path, "\n")
}

# ---------------------------------------------------------------------------
# 3. Optional: CRSP monthly stock returns for 2020
# ---------------------------------------------------------------------------
crsp_2020_path <- file.path(raw_dir, "crsp_monthly_2020.rds")
if (file.exists(crsp_2020_path)) {
  cat("Already exists:", crsp_2020_path, "\n")
} else {
  cat("Downloading CRSP monthly 2020...\n")
  flush.console()
  crsp_2020 <- dbGetQuery(
    wrds,
    "
    SELECT
      permno, permco, date, prc, ret, retx,
      shrout, vol, cfacpr, cfacshr
    FROM crsp.msf
    WHERE date >= DATE '2020-01-01'
      AND date < DATE '2021-01-01'
    "
  )
  saveRDS(crsp_2020, crsp_2020_path)
  cat("Saved", nrow(crsp_2020), "rows to", crsp_2020_path, "\n")
}

audit <- data.frame(
  file = c(
    "compustat_funda_2011_2019.rds",
    "compustat_emp_txditc_2011_2019.rds",
    "patents_meta_2011_2019.rds",
    "patent_gvkey_links_2011_2019.rds",
    "patent_citations_2011_2019.rds",
    "crsp_monthly_2011_2019.rds",
    "crsp_monthly_2020.rds",
    "crsp_msi_2011_2020.rds",
    "crsp_security_names_2011_2019.rds",
    "compustat_crsp_link_history.rds"
  ),
  stringsAsFactors = FALSE
)
audit$exists <- file.exists(file.path(raw_dir, audit$file))
print(audit)
write.csv(
  audit,
  file.path(metadata_dir, "data_audit_after_download.csv"),
  row.names = FALSE
)

cat("\nDownload / audit complete.\n")
