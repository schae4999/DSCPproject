# Assigns problems to five cross-validation folds while balancing
# the number of submissions across folds. All submissions for
# the same problem are assigned to the same fold.

library(tidyverse)

args <- commandArgs(trailingOnly = TRUE)

input_file <- args[1]
output_file <- args[2]

set.seed(405)

k <- 5

problems <- read_csv(
  input_file,
  col_select = problem_id,
  show_col_types = FALSE
) |>
  count(problem_id, name = "n_submissions") |>
  slice_sample(prop = 1) |>
  arrange(desc(n_submissions))

fold_sizes <- rep(0, k)
problems$fold <- integer(nrow(problems))

for (i in seq_len(nrow(problems))) {
  fold <- which.min(fold_sizes)

  problems$fold[i] <- fold

  fold_sizes[fold] <- fold_sizes[fold] +
    problems$n_submissions[i]
}

fold_summary <- problems |>
  group_by(fold) |>
  summarize(
    n_problems = n(),
    n_submissions = sum(n_submissions),
    .groups = "drop"
  )

print(fold_summary)

stopifnot(!anyDuplicated(problems$problem_id))
stopifnot(all(problems$fold %in% seq_len(k)))
stopifnot(sum(fold_sizes) == sum(problems$n_submissions))

write_csv(problems, output_file)

cat("Fold creation completed successfully.\n")