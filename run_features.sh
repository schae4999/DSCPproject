#!/bin/bash

# Runs feature extraction for one problem archive
# inside the Apptainer container.

set -e

problem_id=$1

mkdir -p work

mv "${problem_id}.tar.gz" work/
mv extract_code_features.py work/

apptainer exec \
  --containall \
  --cleanenv \
  --no-mount hostfs,home,cwd,bind-paths \
  --bind "$PWD/work:/work" \
  --pwd /work \
  features.sif \
  python3 extract_code_features.py \
  "${problem_id}.tar.gz" \
  "${problem_id}_features.csv"

mv "work/${problem_id}_features.csv" .

rm -rf work