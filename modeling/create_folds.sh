#!/bin/bash

# Creates problem-grouped cross-validation folds
# using the R environment in the Apptainer container.

set -e

apptainer exec R_tidyverse_FITSio.sif \
  Rscript create_folds.R clean_features.csv folds.csv