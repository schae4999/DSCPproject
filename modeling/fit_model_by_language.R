# Fits a candidate regression model using one fold as the test
# set and the remaining four folds as the training set.
# Evaluates predictions on the original CPU time scale.

library(tidyverse)

args <- commandArgs(trailingOnly = TRUE)

input_file <- args[1]
fold_file <- args[2]
model_id <- as.integer(args[3])
test_fold <- as.integer(args[4])
output_file <- args[5]

data <- read_csv(input_file, show_col_types = FALSE)
folds <- read_csv(fold_file, show_col_types = FALSE)

data <- data |>
  left_join(
    select(folds, problem_id, fold),
    by = "problem_id"
  ) |>
  mutate(language = factor(language))

stopifnot(!anyNA(data$fold))
stopifnot(model_id %in% 1:4)
stopifnot(test_fold %in% 1:5)

formulas <- list(
  # M1: Original response and predictors.
  cpu_time ~ language + code_size + line_count +
    loop_count + max_loop_depth + function_count +
    time_limit + memory_limit,

  # M2: Log-transformed response.
  log1p(cpu_time) ~ language + code_size + line_count +
    loop_count + max_loop_depth + function_count +
    time_limit + memory_limit,

  # M3: Log-transformed response and numeric predictors.
  log1p(cpu_time) ~ language +
    log1p(code_size) + log1p(line_count) +
    log1p(loop_count) + log1p(max_loop_depth) +
    log1p(function_count) + log1p(time_limit) +
    log1p(memory_limit),

  # M4: Language-specific predictor effects.
  log1p(cpu_time) ~ language * (
    log1p(code_size) + log1p(line_count) +
    log1p(loop_count) + log1p(max_loop_depth) +
    log1p(function_count) + log1p(time_limit) +
    log1p(memory_limit)
  )
)

train <- data |> filter(fold != test_fold)
test <- data |> filter(fold == test_fold)

rm(data)
gc()

model <- lm(
  formulas[[model_id]],
  data = train
)

pred <- predict(model, newdata = test)

if (model_id != 1) {
  smear <- mean(exp(residuals(model)))
  pred <- exp(pred) * smear - 1
}

pred <- pmax(pred, 0)

actual <- test$cpu_time

results <- tibble(
  model = model_id,
  fold = test_fold,
  n_train = nrow(train),
  n_test = nrow(test),
  rmse = sqrt(mean((actual - pred)^2)),
  mae = mean(abs(actual - pred)),
  r_squared = 1 -
    sum((actual - pred)^2) /
    sum((actual - mean(actual))^2)
)

print(results)

write_csv(results, output_file)

language_results <- tibble(
  language = test$language,
  error_ms = actual - pred
) |>
  group_by(language) |>
  summarise(
    n_test = n(),
    sum_abs_error = sum(abs(error_ms)),
    sum_sq_error = sum(error_ms^2),
    .groups = "drop"
  ) |>
  mutate(model = model_id, fold = test_fold, .before = 1)

language_output_file <- paste0(
  tools::file_path_sans_ext(output_file),
  "_by_language.csv"
)

write_csv(language_results, language_output_file)

cat("Model fitting completed successfully.\n")