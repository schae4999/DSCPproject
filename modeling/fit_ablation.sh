#!/bin/bash

# Fits one ablation model for one cross-validation fold.

set -e

model_id=$1
test_fold=$2

apptainer exec R_tidyverse_FITSio.sif \
  Rscript fit_ablation.R \
  clean_features.csv \
  folds.csv \
  "$model_id" \
  "$test_fold" \
  "${model_id}_fold_${test_fold}.csv"