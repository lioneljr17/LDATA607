# scripts/05_predictive_modeling.R
# DATA 607 Final Project: Predictive Logistic Regression Modeling for Flight Delays

suppressPackageStartupMessages({
  library(readr)
  library(dplyr)
  library(broom)
  library(pROC)
  library(ggplot2)
  library(scales)
})

cat("=== Step 1: Loading Analytical Dataset & Splitting ===\n")
flights <- readRDS("data/processed/flights_weather_2025.rds")

# Focus on operated flights with complete records
model_df <- flights %>%
  filter(Cancelled == 0, !is.na(DepDel15), !is.na(temp_c)) %>%
  select(
    DepDel15, Month, Origin, Season, TimeOfDay, IsWeekend,
    temp_c, precipitation_mm, snowfall_cm, wind_speed_kmh, CRSDepHour
  )

# Chronological Train/Test Split (Months 1-9 Train, Months 10-12 Test)
train_df <- model_df %>% filter(Month <= 9)
test_df  <- model_df %>% filter(Month >= 10)

cat(sprintf("Training records (Jan-Sep 2025): %d (%.1f%% delayed)\n", 
            nrow(train_df), 100 * mean(train_df$DepDel15)))
cat(sprintf("Testing records  (Oct-Dec 2025): %d (%.1f%% delayed)\n", 
            nrow(test_df), 100 * mean(test_df$DepDel15)))

cat("\n=== Step 2: Fitting Logistic Regression Model ===\n")
model_formula <- DepDel15 ~ Origin + Season + TimeOfDay + IsWeekend + 
  temp_c + precipitation_mm + snowfall_cm + wind_speed_kmh

delay_model <- glm(model_formula, data = train_df, family = binomial(link = "logit"))

cat("Model Summary:\n")
print(summary(delay_model))

# Fast Wald Odds Ratios & Confidence Intervals
coef_summary <- summary(delay_model)$coefficients
model_tidy <- tibble(
  term = rownames(coef_summary),
  estimate = coef_summary[, "Estimate"],
  std.error = coef_summary[, "Std. Error"],
  statistic = coef_summary[, "z value"],
  p.value = coef_summary[, "Pr(>|z|)"],
  OddsRatio = exp(coef_summary[, "Estimate"]),
  CI_Lower = exp(coef_summary[, "Estimate"] - 1.96 * coef_summary[, "Std. Error"]),
  CI_Upper = exp(coef_summary[, "Estimate"] + 1.96 * coef_summary[, "Std. Error"])
)

cat("\nOdds Ratios & 95% Confidence Intervals:\n")
print(model_tidy)

cat("\n=== Step 3: Model Evaluation on Out-of-Sample Test Set ===\n")
test_df$predicted_prob <- predict(delay_model, newdata = test_df, type = "response")

# Compute ROC and AUC
roc_obj <- roc(response = test_df$DepDel15, predictor = test_df$predicted_prob, quiet = TRUE)
auc_val <- as.numeric(auc(roc_obj))
cat(sprintf("Test Set ROC-AUC: %.4f\n", auc_val))

# Threshold Analysis at 0.20, 0.25, 0.30, 0.50
compute_metrics <- function(actual, pred_prob, threshold = 0.5) {
  pred_class <- if_else(pred_prob >= threshold, 1L, 0L)
  tp <- sum(actual == 1 & pred_class == 1)
  tn <- sum(actual == 0 & pred_class == 0)
  fp <- sum(actual == 0 & pred_class == 1)
  fn <- sum(actual == 1 & pred_class == 0)
  
  accuracy    <- (tp + tn) / (tp + tn + fp + fn)
  sensitivity <- tp / (tp + fn)
  specificity <- tn / (tn + fp)
  precision   <- tp / (tp + fp)
  f1          <- 2 * (precision * sensitivity) / (precision + sensitivity)
  
  tibble(
    Threshold = threshold,
    Accuracy = accuracy,
    Sensitivity = sensitivity,
    Specificity = specificity,
    Precision = precision,
    F1_Score = f1,
    TP = tp, TN = tn, FP = fp, FN = fn
  )
}

eval_table <- bind_rows(
  compute_metrics(test_df$DepDel15, test_df$predicted_prob, 0.20),
  compute_metrics(test_df$DepDel15, test_df$predicted_prob, 0.25),
  compute_metrics(test_df$DepDel15, test_df$predicted_prob, 0.30),
  compute_metrics(test_df$DepDel15, test_df$predicted_prob, 0.50)
)

cat("\nThreshold Performance Metrics:\n")
print(eval_table)

# Plot ROC Curve
roc_df <- tibble(
  FPR = 1 - roc_obj$specificities,
  TPR = roc_obj$sensitivities
)

p_roc <- ggplot(roc_df, aes(x = FPR, y = TPR)) +
  geom_line(color = "#2563eb", linewidth = 1.3) +
  geom_abline(intercept = 0, slope = 1, linetype = "dashed", color = "#94a3b8") +
  annotate("text", x = 0.60, y = 0.25, 
           label = sprintf("Holdout AUC = %.3f\nTraining: Jan-Sep 2025\nTesting: Oct-Dec 2025", auc_val),
           size = 4, fontface = "bold", color = "#1e293b", hjust = 0) +
  scale_x_continuous(labels = percent_format(accuracy = 1), limits = c(0, 1)) +
  scale_y_continuous(labels = percent_format(accuracy = 1), limits = c(0, 1)) +
  labs(
    title = "Receiver Operating Characteristic (ROC) Curve",
    subtitle = "Predictive Logistic Model: 15+ Min Flight Departure Delay Risk",
    x = "False Positive Rate (1 - Specificity)",
    y = "True Positive Rate (Sensitivity)"
  ) +
  theme_minimal(base_size = 13) +
  theme(
    plot.title = element_text(face = "bold", size = 14, color = "#1e293b"),
    panel.grid.minor = element_blank(),
    panel.grid.major = element_line(color = "#f1f5f9")
  )

ggsave("reports/figures/fig5_model_roc.png", p_roc, width = 7, height = 5, dpi = 300)

# Save artifacts
saveRDS(delay_model, "data/processed/delay_model.rds")
saveRDS(list(
  model_tidy = model_tidy,
  eval_table = eval_table,
  auc = auc_val,
  roc_df = roc_df
), "data/processed/model_evaluation.rds")

cat("\nModel and evaluation artifacts saved successfully.\n")

