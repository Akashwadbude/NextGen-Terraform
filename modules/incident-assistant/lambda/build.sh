#!/usr/bin/env bash
# =============================================================================
# File   : modules/incident-assistant/lambda/build.sh
# Purpose: Build the Lambda package into lambda/build/ (handler + dependencies).
#          Terraform zips that folder (archive_file in ../main.tf), so run this
#          before plan/apply of 05-observability. Jenkins does it in the
#          "Build Lambda" stage. Needs python3 and pip on the agent.
# =============================================================================
set -euo pipefail
cd "$(dirname "$0")"

rm -rf build
mkdir -p build

# Wheels for the Lambda runtime (Linux x86_64, Python 3.13), whatever machine builds it.
python3 -m pip install \
  --quiet \
  --requirement requirements.txt \
  --target build \
  --platform manylinux2014_x86_64 \
  --implementation cp \
  --python-version 3.13 \
  --only-binary=:all:

cp src/*.py build/
echo "Lambda package ready in $(pwd)/build"
