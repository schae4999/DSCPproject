# CodeNet: Modeling Findings

## 1. Research question

Can we predict CPU execution time (in milliseconds) for accepted programming submissions using static source code features, programming language, and problem constraints, without executing the code?

## 2. Data preparation and feature extraction

### 2.1. Preprocessing

- Filtered submissions to include only C, C++, Java, and Python.
- Kept accepted submissions with valid CPU times and available time and memory limits.
- Combined submission-level and problem-level metadata.
- Packaged source code and metadata into separate `.tar.gz` files by problem ID for parallel processing on CHTC.

### 2.2. Feature extraction

- Used Tree-sitter to extract static source code features.
- Ran 3,975 parallel feature extraction jobs on CHTC, one per problem.
- Processed 6,786,859 submissions.

### 2.3. Data cleaning

- Removed 114,719 submissions with parsing/preprocessing errors.
- Checked for missing values, duplicate submissions, and invalid feature values.
- Retained 6,672,140 submissions across 3,967 problems.

| Language | Clean submissions |
|---|---:|
| C | 289,929 |
| C++ | 4,239,797 |
| Java | 348,354 |
| Python | 1,794,060 |
| **Total** | **6,672,140** |

### 2.4. Variables

The response variable is `cpu_time` (milliseconds).

| Predictor | Description |
|---|---|
| `language` | Programming language |
| `code_size` | Source code size in bytes |
| `line_count` | Number of source code lines |
| `loop_count` | Number of loops |
| `max_loop_depth` | Maximum loop nesting depth |
| `function_count` | Number of functions |
| `time_limit` | Problem time limit |
| `memory_limit` | Problem memory limit |

## 3. Exploratory data analysis

CPU execution time is strongly right-skewed, with many very fast submissions and a small number of much slower ones.

| Statistic | CPU time (ms) |
|---|---:|
| Minimum | 0 |
| First quartile | 1 |
| Median | 17 |
| Mean | 115.9 |
| Third quartile | 77 |
| Maximum | 39,910 |

There are 450,714 zero-valued CPU time measurements, which is one reason I used `log1p()` rather than `log()` for transformed models.

Execution time distributions differ across programming languages. However, the individual numeric predictors generally have weak linear relationships with CPU time.

| Predictor | Pearson correlation with CPU time |
|---|---:|
| Time limit | 0.294 |
| Maximum loop depth | 0.166 |
| Loop count | 0.165 |
| Line count | 0.094 |
| Code size | 0.076 |
| Function count | 0.049 |
| Memory limit | -0.005 |

Several code features are also correlated with one another, particularly line count, loop count, and function count. These findings motivated trying transformations and language-specific relationships in addition to ordinary linear regression.

## 4. Evaluation methodology

I used five-fold cross-validation grouped by `problem_id`. All submissions for a particular problem belong to the same fold, preventing submissions solving the same problem from appearing in both training and test sets.

Each fold contains exactly 1,334,428 submissions. Each model is trained on 5,337,712 submissions and evaluated on the remaining fold. All models use the same folds for fair comparison.

The evaluation metrics are pooled root mean squared error (RMSE), mean absolute error (MAE), and mean test-fold R². RMSE and MAE are measured in milliseconds. Lower RMSE and MAE and higher R² are better. Pooled RMSE combines squared errors across all held-out submissions; mean R² averages the five fold-specific scores, each calculated relative to its test-fold mean.

## 5. Regression models I tried

| Model | Response | Predictors |
|---|---|---|
| M1 | CPU time | Language and all seven numeric predictors |
| M2 | log1p(CPU time) | Language and all seven untransformed numeric predictors |
| M3 | log1p(CPU time) | Language and log1p-transformed numeric predictors |
| M4 | log1p(CPU time) | Same as M3, with language-by-numeric-predictor interactions |

M1 is the original multiple linear regression. M2 and M3 were intended to address skewness and potentially nonlinear relationships. M4 allows the relationships between numeric predictors and runtime to differ by language.

For the log-response models, I converted predictions back to milliseconds using a smearing correction estimated from training residuals. Negative predictions were clipped to zero for all regression models.

I ran 20 independent model-fold fits on CHTC.

| Model | Pooled RMSE (ms) | MAE (ms) | Mean R² |
|---|---:|---:|---:|
| **M1** | **457.91** | **137.19** | **0.1106** |
| M2 | 3.28 × 10^41 | 1.27 × 10^38 | -6.09 × 10^77 |
| M3 | 982.13 | 171.67 | -3.0167 |
| M4 | 626.89 | 145.76 | -0.6130 |

**Finding:** The simplest model, M1, performed best on all three metrics. Transforming the response and predictors did not improve prediction accuracy on the original millisecond scale.

M2 produced extremely large prediction errors. A likely explanation is that extreme log-scale predictions were amplified by exponentiation during back-transformation, possibly also affected by the smearing correction. This has not yet been confirmed by inspecting individual predictions. M2's results are retained rather than silently discarded.

## 6. Baseline comparison

To determine whether M1 provides meaningful improvement, I evaluated two simple baselines using the same folds:

- B1: Predict the global mean CPU time calculated from the training data.
- B2: Predict the mean CPU time for the submission's language, calculated from the training data.

| Model | Pooled RMSE (ms) | MAE (ms) | Mean R² |
|---|---:|---:|---:|
| B1: Global mean | 490.14 | 154.98 | -0.0042 |
| B2: Language mean | 486.17 | 147.40 | 0.0148 |
| **M1: Full regression** | **457.91** | **137.19** | **0.1106** |

Relative to B2, M1 reduces RMSE by approximately 5.81% and MAE by 6.93%. M1 also has lower RMSE and MAE than both baselines in every fold.

**Finding:** Programming language alone has limited predictive power. Adding code features and problem constraints improves performance, but the overall improvement is modest.

## 7. Predictor contribution analysis (ablation)

I fitted two additional models to distinguish the predictive contribution of code features from that of problem constraints. This required 10 additional parallel model-fold fits.

| Model | Language | Code features | Problem constraints |
|---|:---:|:---:|:---:|
| B2 | Yes | No | No |
| A1 | Yes | No | Yes |
| A2 | Yes | Yes | No |
| M1 | Yes | Yes | Yes |

| Model | Pooled RMSE (ms) | MAE (ms) | Mean R² |
|---|---:|---:|---:|
| B2 | 486.17 | 147.40 | 0.0148 |
| A1 | 465.15 | 145.97 | 0.0818 |
| A2 | 474.29 | 138.78 | 0.0598 |
| **M1** | **457.91** | **137.19** | **0.1106** |

Relative to the language-only baseline:

| Added predictors | RMSE reduction | MAE reduction |
|---|---:|---:|
| Problem constraints (A1) | 4.32% | 0.97% |
| Static code features (A2) | 2.44% | 5.85% |
| Both (M1) | 5.81% | 6.93% |

Problem constraints are more useful for reducing RMSE, whereas static code features are more useful for reducing MAE. Combining both gives the best overall performance.

The most important comparison for our research question is A1 versus M1: adding static code features when language and problem constraints are already known reduces RMSE by approximately 1.56% and MAE by 6.01%, and increases mean R² from 0.0818 to 0.1106.

**Finding:** Static source code features provide incremental predictive information beyond language and problem constraints. These are predictive comparisons, not estimates of causal effects.

### 7.1. Per-language ablation (A1 vs. M1)

To check whether static code features improved predictions across languages,
we compared A1 (language and problem constraints) with M1 (the same predictors
plus static code features). We pooled held-out errors for each language
across the same five problem-grouped folds. Percentage reductions are
relative to A1. A negative reduction indicates an increase in error.

| Language | A1 MAE (ms) | M1 MAE (ms) | MAE reduction | A1 RMSE (ms) | M1 RMSE (ms) | RMSE reduction |
|---|---:|---:|---:|---:|---:|---:|
| C | 70.90 | 66.36 | 6.41% | 203.03 | 204.34 | -0.64% |
| C++ | 107.84 | 101.83 | 5.58% | 356.93 | 350.77 | 1.73% |
| Java | 228.41 | 217.75 | 4.67% | 520.47 | 516.99 | 0.67% |
| Python | 232.19 | 216.56 | 6.73% | 666.57 | 656.04 | 1.58% |

**Finding:** Adding static code features reduced MAE in all four languages,
with the largest percentage reduction in Python. RMSE decreased slightly
for C++, Java, and Python and increased by 0.64% for C.

## 8. Main conclusions

- Ordinary multiple linear regression performed better than the transformed alternatives tested.
- Both static code features and problem constraints improve prediction relative to simple baselines.
- M1 consistently achieves the lowest RMSE across all five folds among the baseline, ablation, and regression models.
- Despite these improvements, M1's mean held-out R² is only about 0.111. Most execution-time variability remains unexplained.
- The results suggest that static features are useful but insufficient for accurate CPU time prediction on unseen programming problems.

Possible limitations include the absence of actual input sizes, loop iteration counts, algorithmic complexity measurements, and execution environment information. The dataset is also imbalanced across languages, so aggregate metrics are dominated by the more common languages. The evaluation is submission-weighted and applies to accepted submissions in the four selected languages, not necessarily to all CodeNet submissions.
