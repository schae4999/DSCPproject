# Evaluates the contribution of static code features
# and problem constraints to CPU time prediction.

library(tidyverse)

args <- commandArgs(trailingOnly = TRUE)

input_file <- args[1]
fold_file <- args[2]
model_id <- args[3]
test_fold <- as.integer(args[4])
output_file <- args[5]

# Load data and assign cross-validation folds.
data <- read_csv(input_file, show_col_types = FALSE)
folds <- read_csv(fold_file, show_col_types = FALSE)

data <- data |>
  left_join(
    select(folds, problem_id, fold),
    by = "problem_id"
  ) |>
  mutate(language = factor(language))

stopifnot(!anyNA(data$fold))
stopifnot(model_id %in% c("A1", "A2"))
stopifnot(test_fold %in% 1:5)

# Define predictor combinations.
formulas <- list(
  A1 = cpu_time ~ language +
    time_limit +
    memory_limit,

  A2 = cpu_time ~ language +
    code_size +
    line_count +
    loop_count +
    max_loop_depth +
    function_count
)

# Split data using the existing folds.
train <- data |> filter(fold != test_fold)
test <- data |> filter(fold == test_fold)

rm(data)
gc()

# Fit the selected regression model.
model <- lm(formulas[[model_id]], data = train)

# Predict CPU time in milliseconds.
pred <- predict(model, newdata = test)
pred <- pmax(pred, 0)

actual <- test$cpu_time

# Calculate evaluation metrics.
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

cat("Ablation model fitting completed successfully.\n")