#!/usr/bin/env bash
set -euo pipefail

MODEL_NAME="Qwen3-0.6B-Q4_K_M.gguf"
MODEL_SHA256="b0638f08417a2d3c8652760462eb5407c6e30173cf9608ad0820757a281eea0e"
MODEL_REVISION="8e42d41f70cb6c571f58c3f31bd9287b372d97cc"
MODEL_URL="https://huggingface.co/Qwen/Qwen3-0.6B-GGUF/resolve/${MODEL_REVISION}/${MODEL_NAME}"
MODEL_DIR="$(cd "$(dirname "$0")/.." && pwd)/assets/models"
MODEL_PATH="${MODEL_DIR}/${MODEL_NAME}"

mkdir -p "${MODEL_DIR}"

if [[ -f "${MODEL_PATH}" ]] && echo "${MODEL_SHA256}  ${MODEL_PATH}" | sha256sum --check --status; then
  echo "Verified bundled model already exists: ${MODEL_PATH}"
  exit 0
fi

tmp_path="${MODEL_PATH}.download"
trap 'rm -f "${tmp_path}"' EXIT

echo "Downloading the pinned offline AI model for packaging (about 397 MB)..."
curl --fail --location --retry 3 --retry-delay 2 --output "${tmp_path}" "${MODEL_URL}"
echo "${MODEL_SHA256}  ${tmp_path}" | sha256sum --check
mv "${tmp_path}" "${MODEL_PATH}"
echo "Verified model ready for Flutter asset bundling."
