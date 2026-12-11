# Shared analysis helpers for innovation–return tests.
# Regression tables use broom::tidy (course format).

winsorize_vec <- function(x, p_low = 0.01, p_high = 0.99) {
  if (all(is.na(x))) return(x)
  qs <- quantile(x, probs = c(p_low, p_high), na.rm = TRUE, names = FALSE, type = 7)
  pmin(pmax(x, qs[1]), qs[2])
}

assign_terciles <- function(df, measure_col) {
  df %>%
    filter(!is.na(.data[[measure_col]])) %>%
    group_by(form_year) %>%
    mutate(
      tercile = ntile(.data[[measure_col]], 3),
      tercile_lab = factor(
        tercile,
        levels = 1:3,
        labels = c("Low", "Mid", "High")
      )
    ) %>%
    ungroup()
}

portfolio_monthly <- function(df, measure_col, return_col = "ret_w") {
  ranked <- assign_terciles(df, measure_col)
  ranked %>%
    group_by(yyyymm, date, tercile_lab) %>%
    summarise(
      vw_ret = weighted.mean(.data[[return_col]], w = mktcap, na.rm = TRUE),
      n_firms = n(),
      .groups = "drop"
    )
}

hl_series <- function(port_monthly) {
  wide <- port_monthly %>%
    select(yyyymm, date, tercile_lab, vw_ret) %>%
    tidyr::pivot_wider(names_from = tercile_lab, values_from = vw_ret)
  wide %>%
    mutate(hl = High - Low) %>%
    filter(!is.na(hl))
}

summarise_hl <- function(hl_df) {
  tibble::tibble(
    n_months = nrow(hl_df),
    mean_hl = mean(hl_df$hl, na.rm = TRUE),
    sd_hl = sd(hl_df$hl, na.rm = TRUE),
    t_stat = mean_hl / (sd_hl / sqrt(n_months)),
    p_value = 2 * pt(-abs(t_stat), df = n_months - 1)
  )
}

bootstrap_hl <- function(hl_df, bootsize = 250, seed = 3112) {
  set.seed(seed)
  n <- nrow(hl_df)
  boots <- replicate(bootsize, {
    idx <- sample.int(n, size = n, replace = TRUE)
    mean(hl_df$hl[idx], na.rm = TRUE)
  })
  tibble::tibble(
    boot_mean = mean(boots),
    boot_se = sd(boots),
    ci_low = as.numeric(quantile(boots, 0.025)),
    ci_high = as.numeric(quantile(boots, 0.975)),
    bootsize = bootsize
  )
}

fit_return_reg <- function(df, measure_col, return_col = "ret_w") {
  dat <- df %>%
    filter(
      !is.na(.data[[measure_col]]),
      !is.na(.data[[return_col]]),
      !is.na(log_mktcap),
      !is.na(bm)
    )
  fml <- as.formula(
    paste0(
      return_col, " ~ ", measure_col,
      " + log_mktcap + bm + factor(industry_group) + factor(fyear)"
    )
  )
  lm(fml, data = dat)
}

# broom::tidy of one fitted model, with sample size / adj R2 attached
tidy_reg <- function(fit, model_label = NULL) {
  out <- broom::tidy(fit, conf.int = TRUE)
  gl <- broom::glance(fit)
  out$n <- gl$nobs
  out$adj_r2 <- gl$adj.r.squared
  if (!is.null(model_label)) out$model <- model_label
  out
}

bootstrap_coef <- function(df, measure_col, return_col = "ret_w",
                           bootsize = 250, seed = 3112) {
  set.seed(seed)
  dat <- df %>%
    filter(
      !is.na(.data[[measure_col]]),
      !is.na(.data[[return_col]]),
      !is.na(log_mktcap),
      !is.na(bm)
    )
  n <- nrow(dat)
  fml <- as.formula(
    paste0(
      return_col, " ~ ", measure_col,
      " + log_mktcap + bm + factor(industry_group) + factor(fyear)"
    )
  )
  coefs <- replicate(bootsize, {
    idx <- sample.int(n, size = n, replace = TRUE)
    fit <- tryCatch(lm(fml, data = dat[idx, , drop = FALSE]), error = function(e) NULL)
    if (is.null(fit)) return(NA_real_)
    unname(coef(fit)[measure_col])
  })
  coefs <- coefs[is.finite(coefs)]
  tibble::tibble(
    term = measure_col,
    boot_mean = mean(coefs),
    boot_se = sd(coefs),
    ci_low = as.numeric(quantile(coefs, 0.025)),
    ci_high = as.numeric(quantile(coefs, 0.975)),
    bootsize = length(coefs)
  )
}
