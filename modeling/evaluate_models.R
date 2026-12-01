# Combines cross-validation results and compares the predictive
# performance of the four regression models.

library(tidyverse)

work_dir <- "/home/groups/STAT_DSCP/Group8_work"
results_dir <- file.path(work_dir, "model_results")
output_dir <- file.path(work_dir, "evaluation")

dir.create(output_dir, showWarnings = FALSE)

# Locate model result files.
files <- list.files(
  results_dir,
  pattern = "[.]csv$",
  full.names = TRUE
)

cat("Results directory:", results_dir, "\n")
cat("Files found:", length(files), "\n")
print(files)

# Combine cross-validation results.
results <- map_dfr(files, read_csv, show_col_types = FALSE)

cat("Rows loaded:", nrow(results), "\n")
print(results)

# Validate model-fold combinations.
stopifnot(length(files) == 20)
stopifnot(nrow(results) == 20)
stopifnot(nrow(distinct(results, model, fold)) == 20)

results <- results |>
  arrange(model, fold)

# Summarize cross-validation performance.
model_summary <- results |>
  group_by(model) |>
  summarize(
    mean_rmse = mean(rmse),
    sd_rmse = sd(rmse),
    pooled_rmse = sqrt(weighted.mean(rmse^2, n_test)),
    mean_mae = weighted.mean(mae, n_test),
    sd_mae = sd(mae),
    mean_r_squared = mean(r_squared),
    sd_r_squared = sd(r_squared),
    .groups = "drop"
  ) |>
  arrange(pooled_rmse)

print(model_summary)

# Save individual and summarized results.
write_csv(
  results,
  file.path(output_dir, "cv_results.csv")
)

write_csv(
  model_summary,
  file.path(output_dir, "model_summary.csv")
)

# Reshape evaluation metrics for visualization.
plot_data <- results |>
  mutate(model = paste0("M", model)) |>
  pivot_longer(
    cols = c(rmse, mae, r_squared),
    names_to = "metric",
    values_to = "value"
  )

# Compare model performance across folds.
p <- ggplot(plot_data, aes(x = model, y = value, color = model)) +
  geom_boxplot(outlier.shape = NA) +
  geom_point(size = 2, alpha = 0.7) +
  facet_wrap(~metric, scales = "free_y") +
  labs(
    title = "Cross-Validation Performance by Model",
    x = "Regression Model",
    y = "Metric Value"
  ) +
  theme_minimal() +
  theme(legend.position = "none")

ggsave(
  file.path(output_dir, "model_comparison.png"),
  p,
  width = 10,
  height = 5,
  bg = "white"
)

cat("Model evaluation completed successfully.\n")