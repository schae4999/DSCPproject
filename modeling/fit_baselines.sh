#!/bin/bash

# Evaluates global and language-specific baseline models.

set -e

apptainer exec R_tidyverse_FITSio.sif \
  Rscript fit_baselines.R \
  clean_features.csv \
  folds.csv \
  baseline_results.csv