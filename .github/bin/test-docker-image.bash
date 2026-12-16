#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2025-2026 Kaptain contributors (Fred Cooke)
#
# test-docker-image.bash - postDockerTests hook: check each built image holds
# Node and the pnpm the Dockerfile pins, for its own architecture.
#
# The image of the platform this machine runs natively is run: Node and pnpm
# each say their version, and pnpm installs a project that depends on nothing,
# with no network, which shows it runs as a build will run it.
#
# The other platform's image is not started: it would run under emulation.
# pnpm is copied out of a container that is made and never started, and its
# header is read to see which machine it is for.
#
# Both images are checked, without running them, for the setting that keeps
# out anything published in the last two weeks.
#
# Inputs (environment variables):
#   DOCKER_IMAGE_FULL_URI - The image built, without its platform suffix
#   DOCKER_PLATFORM       - The platforms built, comma separated
#   IMAGE_BUILD_COMMAND   - podman or docker (default: docker)
#   OUTPUT_SUB_PATH       - Build output directory (default: kaptain-out)
#
set -euo pipefail

DOCKER_IMAGE_FULL_URI="${DOCKER_IMAGE_FULL_URI:?DOCKER_IMAGE_FULL_URI is required}"
DOCKER_PLATFORM="${DOCKER_PLATFORM:?DOCKER_PLATFORM is required}"
IMAGE_BUILD_COMMAND="${IMAGE_BUILD_COMMAND:-docker}"
OUTPUT_SUB_PATH="${OUTPUT_SUB_PATH:-kaptain-out}"

DOCKERFILE="src/docker/Dockerfile"

case "$(uname -m)" in
  x86_64|amd64) native_platform="linux/amd64" ;;
  aarch64|arm64) native_platform="linux/arm64" ;;
  *) native_platform="" ;;
esac

# What the Dockerfile pins, so the test cannot fall out of step with it
wanted_pnpm=$(awk -F= '/^ARG PNPM_VERSION=/ { print $2; exit }' "${DOCKERFILE}")
wanted_node=$(sed -n 's/^FROM docker\.io\/library\/node:\([0-9.]*\)-.*/\1/p' "${DOCKERFILE}")

fail() {
  echo "FAILED: $1" >&2
  exit 1
}

# The image must carry the two-week rule itself, so that a build gets it
# without asking
require_minimum_release_age() {
  local image="$1"
  local environment
  environment=$("${IMAGE_BUILD_COMMAND}" image inspect --format '{{range .Config.Env}}{{println .}}{{end}}' "${image}")
  grep -qx 'PNPM_CONFIG_MINIMUM_RELEASE_AGE=20160' <<< "${environment}" \
    || fail "${image} does not set the two-week minimum release age"
}

# The machine an ELF file is built for, as the two bytes at offset 18 of its
# header: 3e00 is x86-64 and b700 is AArch64
elf_machine() {
  od -An -tx1 -j18 -N2 "$1" | tr -d ' \n'
}

test_by_running() {
  local image="$1"
  local found

  found=$("${IMAGE_BUILD_COMMAND}" run --rm --network none "${image}" node --version)
  [[ "${found}" == "v${wanted_node}" ]] || fail "node says ${found}, and the Dockerfile pins ${wanted_node}"

  found=$("${IMAGE_BUILD_COMMAND}" run --rm --network none "${image}" pnpm --version)
  [[ "${found}" == "${wanted_pnpm}" ]] || fail "pnpm says ${found}, and the Dockerfile pins ${wanted_pnpm}"

  local project="${OUTPUT_SUB_PATH}/docker-test/project"
  mkdir -p "${project}"
  printf '%s\n' '{ "name": "nothing", "version": "0.0.0", "private": true }' > "${project}/package.json"
  "${IMAGE_BUILD_COMMAND}" run --rm --network none -v "$(pwd)/${project}:/work" "${image}" pnpm install > "${OUTPUT_SUB_PATH}/docker-test/install.log" 2>&1 \
    || { cat "${OUTPUT_SUB_PATH}/docker-test/install.log" >&2; fail "pnpm could not install a project that depends on nothing"; }

  echo "  node ${wanted_node} and pnpm ${wanted_pnpm} run, and pnpm installs with no network"
}

test_without_running() {
  local image="$1"
  local platform="$2"
  local inspect_dir="${OUTPUT_SUB_PATH}/docker-test/${platform//\//-}-inspect"
  local wanted_machine
  local container
  local found

  case "${platform}" in
    linux/amd64) wanted_machine="3e00" ;;
    linux/arm64) wanted_machine="b700" ;;
    *) fail "no check is written for platform ${platform}" ;;
  esac

  mkdir -p "${inspect_dir}"
  container=$("${IMAGE_BUILD_COMMAND}" create "${image}")
  "${IMAGE_BUILD_COMMAND}" cp "${container}:/usr/local/bin/pnpm" "${inspect_dir}/pnpm"
  "${IMAGE_BUILD_COMMAND}" cp "${container}:/usr/local/bin/node" "${inspect_dir}/node"
  "${IMAGE_BUILD_COMMAND}" rm "${container}" > /dev/null

  for tool in pnpm node; do
    found=$(elf_machine "${inspect_dir}/${tool}")
    [[ "${found}" == "${wanted_machine}" ]] || fail "${tool} in ${image} is for machine ${found}, and should be for ${wanted_machine}"
  done
  echo "  node and pnpm are there and are for ${platform}; not started on this machine"
}

mkdir -p "${OUTPUT_SUB_PATH}/docker-test"
IFS=',' read -r -a platforms <<< "${DOCKER_PLATFORM}"

for platform in "${platforms[@]}"; do
  image="${DOCKER_IMAGE_FULL_URI}-${platform//\//-}"
  echo "--- ${image}"
  require_minimum_release_age "${image}"
  if [[ "${platform}" == "${native_platform}" ]]; then
    test_by_running "${image}"
  else
    test_without_running "${image}" "${platform}"
  fi
done

echo "Image tests passed"
