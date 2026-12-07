#!/usr/bin/env bash

# SPDX-FileCopyrightText: Copyright (c) 2026, NVIDIA CORPORATION & AFFILIATES. All rights reserved.
# SPDX-License-Identifier: Apache-2.0

set -euo pipefail

readonly HEAVYDB_REPOSITORY="heavyai/heavydb"
readonly HEAVYDB_REF="c7e0de6df61636af65f9e45aa5f64cf6da5133d0"
readonly REQUIRED_THRIFT_VERSION="0.25.0"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR
REPOSITORY_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
readonly REPOSITORY_ROOT
readonly THRIFT_OUTPUT_DIR="${REPOSITORY_ROOT}/thrift"

readonly -a IDL_FILES=(
  "heavy.thrift"
  "common.thrift"
  "completion_hints.thrift"
  "QueryEngine/extension_functions.thrift"
  "QueryEngine/serialized_result_set.thrift"
)

readonly -a GENERATED_FILES=(
  "Heavy.js"
  "common_types.js"
  "completion_hints_types.js"
  "extension_functions_types.js"
  "heavy_types.js"
  "serialized_result_set_types.js"
)

usage() {
  cat <<EOF
Usage: $0 [--check]

Fetch the pinned HeavyDB Thrift definitions and regenerate JavaScript bindings.

  --check  Verify that the committed bindings match regenerated output.
EOF
}

mode="update"
case "${1:-}" in
  "")
    ;;
  --check)
    mode="check"
    ;;
  -h|--help)
    usage
    exit 0
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac

if [[ $# -gt 1 ]]; then
  usage >&2
  exit 2
fi

for command_name in curl thrift; do
  if ! command -v "${command_name}" >/dev/null 2>&1; then
    echo "error: required command not found: ${command_name}" >&2
    exit 1
  fi
done

actual_thrift_version="$(thrift -version 2>&1 | awk '{print $NF}')"
if [[ "${actual_thrift_version}" != "${REQUIRED_THRIFT_VERSION}" ]]; then
  echo "error: Thrift ${REQUIRED_THRIFT_VERSION} is required; found ${actual_thrift_version}" >&2
  exit 1
fi

temporary_directory="$(mktemp -d "${TMPDIR:-/tmp}/heavyai-connector-thrift.XXXXXX")"
trap 'rm -rf "${temporary_directory}"' EXIT

source_directory="${temporary_directory}/heavydb"
generated_directory="${temporary_directory}/generated"
mkdir -p "${source_directory}/QueryEngine" "${generated_directory}"

raw_base_url="https://raw.githubusercontent.com/${HEAVYDB_REPOSITORY}/${HEAVYDB_REF}"
for idl_file in "${IDL_FILES[@]}"; do
  echo "Fetching ${idl_file}"
  curl \
    --fail \
    --location \
    --retry 3 \
    --show-error \
    --silent \
    --output "${source_directory}/${idl_file}" \
    "${raw_base_url}/${idl_file}"
done

thrift \
  --recurse \
  --gen js \
  -I "${source_directory}" \
  -out "${generated_directory}" \
  "${source_directory}/heavy.thrift"

for generated_file in "${GENERATED_FILES[@]}"; do
  if [[ ! -f "${generated_directory}/${generated_file}" ]]; then
    echo "error: expected generated file is missing: ${generated_file}" >&2
    exit 1
  fi
done

generated_outputs=("${generated_directory}"/*.js)
if [[ "${#generated_outputs[@]}" -ne "${#GENERATED_FILES[@]}" ]]; then
  echo "error: generated file set changed; update GENERATED_FILES after review" >&2
  printf 'generated: %s\n' "${generated_outputs[@]##*/}" >&2
  exit 1
fi

if [[ "${mode}" == "check" ]]; then
  bindings_changed=false
  for generated_file in "${GENERATED_FILES[@]}"; do
    if ! cmp -s \
      "${generated_directory}/${generated_file}" \
      "${THRIFT_OUTPUT_DIR}/${generated_file}"; then
      echo "out of date: thrift/${generated_file}" >&2
      bindings_changed=true
    fi
  done

  if [[ "${bindings_changed}" == "true" ]]; then
    echo "error: run scripts/update-thrift.sh and commit the regenerated bindings" >&2
    exit 1
  fi

  echo "Thrift bindings match HeavyDB ${HEAVYDB_REF} using Thrift ${REQUIRED_THRIFT_VERSION}."
  exit 0
fi

for generated_file in "${GENERATED_FILES[@]}"; do
  cp "${generated_directory}/${generated_file}" "${THRIFT_OUTPUT_DIR}/${generated_file}"
done

echo "Regenerated Thrift bindings from HeavyDB ${HEAVYDB_REF} using Thrift ${REQUIRED_THRIFT_VERSION}."
