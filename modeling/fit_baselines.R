# Evaluates global-mean and language-specific-mean baselines
# using the same problem-grouped cross-validation folds
# as the regression models.

library(tidyverse)

args <- commandArgs(trailingOnly = TRUE)

input_file <- args[1]
fold_file <- args[2]
output_file <- args[3]

# Load only the necessary columns.
data <- read_csv(
  input_file,
  col_select = c(problem_id, language, cpu_time),
  show_col_types = FALSE
)

folds <- read_csv(fold_file, show_col_types = FALSE)

data <- data |>
  left_join(
    select(folds, problem_id, fold),
    by = "problem_id"
  )

stopifnot(!anyNA(data$fold))

# Calculate evaluation metrics.
evaluate <- function(actual, pred, model, fold) {
  tibble(
    model = model,
    fold = fold,
    n_test = length(actual),
    rmse = sqrt(mean((actual - pred)^2)),
    mae = mean(abs(actual - pred)),
    r_squared = 1 -
      sum((actual - pred)^2) /
      sum((actual - mean(actual))^2)
  )
}

results <- list()

for (test_fold in 1:5) {
  train <- data |> filter(fold != test_fold)
  test <- data |> filter(fold == test_fold)

  # B1: Global training mean.
  global_mean <- mean(train$cpu_time)

  pred_global <- rep(global_mean, nrow(test))

  # B2: Language-specific training means.
  language_means <- train |>
    group_by(language) |>
    summarize(
      mean_cpu_time = mean(cpu_time),
      .groups = "drop"
    )

  test <- test |>
    left_join(language_means, by = "language")

  pred_language <- test$mean_cpu_time

  # Fall back to the global mean for unseen languages.
  pred_language[is.na(pred_language)] <- global_mean

  # Evaluate both baselines.
  results[[test_fold]] <- bind_rows(
    evaluate(
      test$cpu_time,
      pred_global,
      "B1",
      test_fold
    ),
    evaluate(
      test$cpu_time,
      pred_language,
      "B2",
      test_fold
    )
  )

  cat("Completed fold", test_fold, "\n")
}

results <- bind_rows(results)

print(results)

write_csv(results, output_file)

# Summarize baseline performance.
baseline_summary <- results |>
  group_by(model) |>
  summarize(
    pooled_rmse = sqrt(weighted.mean(rmse^2, n_test)),
    mean_mae = weighted.mean(mae, n_test),
    mean_r_squared = mean(r_squared),
    .groups = "drop"
  )

print(baseline_summary)

cat("Baseline evaluation completed successfully.\n")