# Construct annual firm capability scores from firm-product export networks.
# The input data are not included in this repository.

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(stringr)
  library(Matrix)
})


compute_loo_capability <- function(firm_product_data, years = 2011:2020) {
  required_columns <- c(
    "shpname",
    "hs6",
    "shpmtquarter",
    "total_valueofgoodsitemcifusd"
  )

  missing_columns <- setdiff(required_columns, names(firm_product_data))
  if (length(missing_columns) > 0) {
    stop(
      "Missing required columns: ",
      paste(missing_columns, collapse = ", ")
    )
  }

  annual_loo_list <- list()

  for (target_year in years) {
    df_year <- firm_product_data %>%
      filter(
        str_sub(as.character(shpmtquarter), 1, 4) == as.character(target_year)
      ) %>%
      group_by(shpname, hs6) %>%
      summarise(
        export_value = sum(total_valueofgoodsitemcifusd, na.rm = TRUE),
        .groups = "drop"
      ) %>%
      filter(export_value > 0)

    if (nrow(df_year) == 0) {
      next
    }

    df_rca <- df_year %>%
      group_by(shpname) %>%
      mutate(firm_total = sum(export_value)) %>%
      group_by(hs6) %>%
      mutate(product_total = sum(export_value)) %>%
      ungroup() %>%
      mutate(
        grand_total = sum(export_value),
        rca = (export_value / firm_total) / (product_total / grand_total)
      )

    # The strict RCA > 1 rule follows the original calculation.
    df_matrix_input <- df_rca %>%
      filter(rca > 1) %>%
      select(shpname, hs6) %>%
      distinct() %>%
      mutate(link = 1) %>%
      pivot_wider(
        names_from = hs6,
        values_from = link,
        values_fill = 0
      )

    if (nrow(df_matrix_input) == 0 || ncol(df_matrix_input) <= 1) {
      next
    }

    M <- as.matrix(df_matrix_input[, -1, drop = FALSE])
    rownames(M) <- df_matrix_input$shpname
    storage.mode(M) <- "double"

    kf0 <- rowSums(M)
    kp0 <- colSums(M)

    M <- M[kf0 > 0, kp0 > 0, drop = FALSE]
    kf0 <- rowSums(M)
    kp0 <- colSums(M)

    if (length(kf0) == 0 || length(kp0) == 0) {
      next
    }

    M_sparse <- Matrix::Matrix(M, sparse = TRUE)
    kf_prev_loo <- kf0

    for (reflection in seq_len(4)) {
      product_score_sums <- as.vector(
        Matrix::crossprod(M_sparse, kf_prev_loo)
      )

      # A product needs at least one other firm for a leave-one-out score.
      valid_products <- kp0 > 1
      product_score_loo <- numeric(length(kp0))
      inverse_other_firms <- numeric(length(kp0))

      product_score_loo[valid_products] <-
        product_score_sums[valid_products] / (kp0[valid_products] - 1)
      inverse_other_firms[valid_products] <-
        1 / (kp0[valid_products] - 1)

      invalid_product_flag <- as.numeric(!valid_products)
      invalid_products_per_firm <- as.vector(
        M_sparse %*% invalid_product_flag
      )
      valid_product_count <- kf0 - invalid_products_per_firm
      valid_product_count[valid_product_count <= 0] <- NA_real_

      firm_score_loo <- (
        as.vector(M_sparse %*% product_score_loo) -
          kf_prev_loo * as.vector(M_sparse %*% inverse_other_firms)
      ) / valid_product_count

      kf_prev_loo <- firm_score_loo
    }

    annual_loo_list[[as.character(target_year)]] <- tibble(
      shpname = rownames(M),
      year = as.integer(target_year),
      k4_loo = kf_prev_loo
    )
  }

  bind_rows(annual_loo_list)
}


attach_pre_entry_capability <- function(
    risk_set,
    quarter_year_lookup,
    capability_panel
) {
  required_risk_columns <- c("shpname", "t_m")
  required_lookup_columns <- c("current_q_num", "year")
  required_capability_columns <- c("shpname", "year", "k4_loo")

  missing_risk_columns <- setdiff(required_risk_columns, names(risk_set))
  missing_lookup_columns <- setdiff(
    required_lookup_columns,
    names(quarter_year_lookup)
  )
  missing_capability_columns <- setdiff(
    required_capability_columns,
    names(capability_panel)
  )

  if (length(missing_risk_columns) > 0) {
    stop(
      "Missing risk-set columns: ",
      paste(missing_risk_columns, collapse = ", ")
    )
  }
  if (length(missing_lookup_columns) > 0) {
    stop(
      "Missing quarter-year lookup columns: ",
      paste(missing_lookup_columns, collapse = ", ")
    )
  }
  if (length(missing_capability_columns) > 0) {
    stop(
      "Missing capability-panel columns: ",
      paste(missing_capability_columns, collapse = ", ")
    )
  }

  risk_set %>%
    select(-any_of(c("t_m_year", "prev_year", "k4_loo_pre"))) %>%
    left_join(
      quarter_year_lookup %>%
        distinct(current_q_num, year) %>%
        rename(t_m = current_q_num, t_m_year = year),
      by = "t_m"
    ) %>%
    mutate(prev_year = t_m_year - 1L) %>%
    left_join(
      capability_panel %>%
        select(shpname, year, k4_loo) %>%
        rename(prev_year = year, k4_loo_pre = k4_loo),
      by = c("shpname", "prev_year")
    )
}


# Example calls (run after preparing the required input objects):
# capability_panel <- compute_loo_capability(firm_product_data)
# risk_set_with_capability <- attach_pre_entry_capability(
#   risk_set_reg,
#   quarter_year_lookup,
#   capability_panel
# )
