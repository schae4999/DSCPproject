library(tidyverse)

args <- commandArgs(trailingOnly = TRUE)

input_file <- args[1]
output_dir <- args[2]

dir.create(output_dir, showWarnings = FALSE, recursive = TRUE)

df <- read_csv(input_file, show_col_types = FALSE)

# Numerical variables
numeric_vars <- c(
  "cpu_time",
  "code_size",
  "time_limit",
  "memory_limit",
  "line_count",
  "loop_count",
  "max_loop_depth",
  "function_count"
)

# Dataset overview
print(dim(df))
print(summary(df))

# Summary statistics by language
language_summary <- df %>%
  group_by(language) %>%
  summarise(
    n = n(),
    mean_cpu = mean(cpu_time),
    median_cpu = median(cpu_time),
    sd_cpu = sd(cpu_time),
    min_cpu = min(cpu_time),
    max_cpu = max(cpu_time),
    zero_cpu = sum(cpu_time == 0),
    .groups = "drop"
  )

print(language_summary)

write_csv(
  language_summary,
  file.path(output_dir, "language_summary.csv")
)

# Numerical summary statistics
numeric_summary <- map_dfr(numeric_vars, function(var) {
  x <- df[[var]]

  tibble(
    name = var,
    mean = mean(x),
    median = median(x),
    sd = sd(x),
    min = min(x),
    max = max(x)
  )
})

write_csv(
  numeric_summary,
  file.path(output_dir, "numeric_summary.csv")
)

# Correlation matrix
cor_matrix <- cor(df[, numeric_vars])

write.csv(
  cor_matrix,
  file.path(output_dir, "correlation.csv")
)

# Reproducible sample for visualization
set.seed(405)

sample_df <- df %>%
  slice_sample(n = 100000)

# Helper function to save plots
save_plot <- function(plot, filename) {
  ggsave(
    file.path(output_dir, filename),
    plot = plot,
    width = 9,
    height = 6,
    dpi = 150,
    bg = "white"
  )
}

# Submission counts by language
p1 <- ggplot(
  language_summary,
  aes(x = language, y = n, fill = language)
) +
  geom_col() +
  labs(
    title = "Number of Submissions by Language",
    x = "Language",
    y = "Number of Submissions"
  ) +
  theme_minimal() +
  theme(legend.position = "none")

save_plot(p1, "language_counts.png")

# CPU time distribution
p2 <- ggplot(sample_df, aes(x = cpu_time)) +
  geom_histogram(bins = 60, fill = "steelblue") +
  labs(
    title = "CPU Execution Time Distribution",
    x = "CPU Time (ms)",
    y = "Count"
  ) +
  theme_minimal()

save_plot(p2, "cpu_distribution.png")

# Log-transformed CPU time distribution
p3 <- ggplot(sample_df, aes(x = log1p(cpu_time))) +
  geom_histogram(bins = 60, fill = "steelblue") +
  labs(
    title = "Log-Transformed CPU Time Distribution",
    x = "log(1 + CPU Time)",
    y = "Count"
  ) +
  theme_minimal()

save_plot(p3, "log_cpu_distribution.png")

# CPU time by language
p4 <- ggplot(
  sample_df,
  aes(
    x = language,
    y = log1p(cpu_time),
    fill = language
  )
) +
  geom_boxplot() +
  labs(
    title = "CPU Execution Time by Language",
    x = "Language",
    y = "log(1 + CPU Time)"
  ) +
  theme_minimal() +
  theme(legend.position = "none")

save_plot(p4, "cpu_by_language.png")

# Predictor relationships with CPU time
for (var in setdiff(numeric_vars, "cpu_time")) {

  p <- ggplot(
    sample_df,
    aes(
      x = log1p(.data[[var]]),
      y = log1p(cpu_time)
    )
  ) +
    geom_point(alpha = 0.05, size = 0.5) +
    facet_wrap(~language) +
    labs(
      title = paste(var, "vs. CPU Time"),
      x = paste0("log(1 + ", var, ")"),
      y = "log(1 + CPU Time)"
    ) +
    theme_minimal()

  save_plot(p, paste0(var, "_vs_cpu.png"))
}

cat("EDA completed successfully.\n")