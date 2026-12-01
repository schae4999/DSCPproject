# Filters CodeNet metadata to retain accepted submissions in C, C++,
# Java, and Python with valid CPU times and available problem constraints
# (time and memory limits). Selects relevant columns, adds problem-level
# constraints, and saves the filtered metadata as a separate CSV file
# for each problem. Prints submission counts per problem and in total.

import csv
from pathlib import Path

metadata_dir = Path("/home/groups/STAT_DSCP/Group8_work/metadata")
output_dir = Path("/home/groups/STAT_DSCP/Group8_work/filtered_metadata")

output_dir.mkdir(exist_ok=True)

languages = {"C", "C++", "Java", "Python"}

columns = [
  "submission_id",
  "problem_id",
  "language",
  "filename_ext",
  "cpu_time",
  "code_size",
  "time_limit",
  "memory_limit"
]

with (metadata_dir / "problem_list.csv").open(newline="") as f:
  problem_info = {
    row["id"]: row
    for row in csv.DictReader(f)
  }

total = 0

for file in sorted(metadata_dir.glob("p[0-9]*.csv")):
  problem_id = file.stem
  limits = problem_info[problem_id]

  if not limits["time_limit"] or not limits["memory_limit"]:
    continue

  count = 0

  with file.open(newline="") as src, \
    (output_dir / file.name).open("w", newline="") as dst:

    reader = csv.DictReader(src)
    writer = csv.DictWriter(dst, fieldnames=columns)
    writer.writeheader()

    for row in reader:
      if row["language"] not in languages:
        continue

      if row["status"] != "Accepted":
        continue

      try:
        if int(row["cpu_time"]) < 0:
          continue
      except (ValueError, TypeError):
        continue

      row["time_limit"] = limits["time_limit"]
      row["memory_limit"] = limits["memory_limit"]

      writer.writerow({col: row[col] for col in columns})
      count += 1

  if count == 0:
    (output_dir / file.name).unlink()
    continue

  total += count
  print(f"{problem_id}: {count} submissions")

print(f"Total submissions: {total}")