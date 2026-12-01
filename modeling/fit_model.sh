#!/bin/bash

# Fits one regression model for one cross-validation fold.

set -e

model_id=$1
test_fold=$2

apptainer exec R_tidyverse_FITSio.sif \
  Rscript fit_model.R \
  clean_features.csv \
  folds.csv \
  "$model_id" \
  "$test_fold" \
  "model_${model_id}_fold_${test_fold}.csv"