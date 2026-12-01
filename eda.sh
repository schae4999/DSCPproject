#!/bin/bash

set -e

apptainer exec R_tidyverse_FITSio.sif \
  Rscript eda.R clean_features.csv eda