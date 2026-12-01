# Reads the original CodeNet archive and packages source code files
# that match the filtered metadata into compressed archives by problem ID.
# Each archive contains filtered metadata and corresponding source code
# files for independent parallel processing in HTCondor.

import csv
import tarfile
from pathlib import Path

work_dir = Path("/home/groups/STAT_DSCP/Group8_work")
metadata_dir = work_dir / "filtered_metadata"
output_dir = work_dir / "job_inputs"

archive_path = Path(
  "/home/groups/STAT_DSCP/Group8_CodeNet/Project_CodeNet.tar.gz"
)

output_dir.mkdir(exist_ok=True)

problems = {file.stem for file in metadata_dir.glob("*.csv")}

print(f"Problems to package: {len(problems)}", flush=True)

current_problem = None
wanted = set()
archive = None
count = 0
total = 0
missing = 0

with tarfile.open(archive_path, "r|gz") as source:
  for member in source:
    source.members.clear()
    parts = member.name.split("/")

    if len(parts) != 5 or not member.isfile():
      continue

    if parts[:2] != ["Project_CodeNet", "data"]:
      continue

    problem_id, language, filename = parts[2:]

    if problem_id not in problems:
      continue

    if problem_id != current_problem:
      if archive is not None:
        archive.close()
        missing += len(wanted)
        print(f"{current_problem}: {count} packaged, "
              f"{len(wanted)} missing", flush=True)

      current_problem = problem_id
      count = 0

      with (metadata_dir / f"{problem_id}.csv").open(newline="") as f:
        wanted = {
          (row["language"],
           f'{row["submission_id"]}.{row["filename_ext"]}')
          for row in csv.DictReader(f)
        }

      archive = tarfile.open(
        output_dir / f"{problem_id}.tar.gz", "w:gz"
      )

      archive.add(
        metadata_dir / f"{problem_id}.csv",
        arcname="metadata.csv"
      )

    if (language, filename) not in wanted:
      continue

    member.name = f"data/{language}/{filename}"

    archive.addfile(member, source.extractfile(member))

    wanted.remove((language, filename))

    count += 1
    total += 1

if archive is not None:
  archive.close()
  missing += len(wanted)
  print(f"{current_problem}: {count} packaged, "
        f"{len(wanted)} missing")

print(f"Total source files packaged: {total}")
print(f"Total missing source files: {missing}")