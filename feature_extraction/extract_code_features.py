# Extracts structural code features from C, C++, Java, and Python
# submissions using Tree-sitter. Processes one problem archive
# and writes the extracted features and metadata to a CSV file.

import csv
import sys
import tarfile
from tree_sitter import Language, Parser
import re
import subprocess

import tree_sitter_c
import tree_sitter_cpp
import tree_sitter_java
import tree_sitter_python

parsers = {
  "C": Parser(Language(tree_sitter_c.language())),
  "C++": Parser(Language(tree_sitter_cpp.language())),
  "Java": Parser(Language(tree_sitter_java.language())),
  "Python": Parser(Language(tree_sitter_python.language()))
}

loop_types = {
  "for_statement",
  "while_statement",
  "do_statement",
  "for_range_loop",
  "enhanced_for_statement"
}

function_types = {
  "function_definition",
  "method_declaration",
  "constructor_declaration"
}

def preprocess_code(code, language):
  if language not in {"C", "C++"}:
    return code

  code = re.sub(
    rb"^[ \t]*#[ \t]*include\b[^\n]*",
    b"",
    code,
    flags=re.MULTILINE
  )

  compiler = "gcc" if language == "C" else "g++"
  lang = "c" if language == "C" else "c++"

  try:
    result = subprocess.run(
      [compiler, "-E", "-P", "-nostdinc", "-x", lang, "-"],
      input=code,
      stdout=subprocess.PIPE,
      stderr=subprocess.PIPE,
      timeout=5
    )

    if result.returncode == 0:
      return result.stdout

  except subprocess.TimeoutExpired:
    pass

  return None

def extract_features(code, language):
  line_count = len(code.splitlines())

  tree = parsers[language].parse(code)

  preprocess_error = 0

  if language in {"C", "C++"}:
    if tree.root_node.has_error or b"#define" in code:
      processed_code = preprocess_code(code, language)

      if processed_code is not None:
        tree = parsers[language].parse(processed_code)
      else:
        preprocess_error = 1

  loop_count = 0
  max_loop_depth = 0
  function_count = 0

  stack = [(tree.root_node, 0)]

  while stack:
    node, depth = stack.pop()

    if node.type in loop_types:
      loop_count += 1
      depth += 1
      max_loop_depth = max(max_loop_depth, depth)

    if node.type in function_types:
      function_count += 1

    for child in node.named_children:
      stack.append((child, depth))

  return {
    "line_count": line_count,
    "loop_count": loop_count,
    "max_loop_depth": max_loop_depth,
    "function_count": function_count,
    "parse_error": int(tree.root_node.has_error),
    "preprocess_error": preprocess_error
  }

archive_path = sys.argv[1]
output_path = sys.argv[2]

with tarfile.open(archive_path, "r|gz") as archive:
  metadata_file = archive.next()

  reader = csv.DictReader(
    archive.extractfile(metadata_file).read().decode("utf-8").splitlines()
  )

  columns = reader.fieldnames + [
    "line_count",
    "loop_count",
    "max_loop_depth",
    "function_count",
    "parse_error",
    "preprocess_error"
  ]

  metadata = {
    (row["language"],
     f'{row["submission_id"]}.{row["filename_ext"]}'): row
    for row in reader
  }

  with open(output_path, "w", newline="") as f:
    writer = csv.DictWriter(f, fieldnames=columns)
    writer.writeheader()

    count = 0

    for member in archive:
      parts = member.name.split("/")

      if len(parts) != 3 or not member.isfile():
        continue

      _, language, filename = parts
      key = (language, filename)

      if key not in metadata:
        continue

      code = archive.extractfile(member).read()

      row = metadata[key]
      row.update(extract_features(code, language))

      writer.writerow(row)
      del metadata[key]
      count += 1

print(f"Processed submissions: {count}")
print(f"Missing submissions: {len(metadata)}")