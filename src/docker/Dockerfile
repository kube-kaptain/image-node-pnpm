# SPDX-License-Identifier: MIT
# Copyright (c) 2025-2026 Kaptain contributors (Fred Cooke)
#
# Node.js with pnpm already in it, for building JavaScript projects without
# fetching a package manager each time.
#
# Everything fetched is pinned, by digest or by checksum, and nothing is
# installed from a package repository, so a rebuild gets the same things.
# When raising a version here, pick one at least two weeks old. For an image
# that means the day it was built, not the day its contents were released.

# --- pnpm ----------------------------------------------------------------------
#
# pnpm is one native program. Each architecture's is published to the npm
# registry as a package holding that file and nothing that runs on install.
# Both are fetched here and the one for this build is kept, so the Node image
# below needs no tools added to it.
FROM docker.io/library/busybox:1.37.0@sha256:5b0da975d434fb4475a57a353c505122dffbe8b066b7414a3a4391e20bc41028 AS fetch

# pnpm 12.24.0, published 2026-11-26
ARG PNPM_VERSION=12.24.0
ARG PNPM_SHA256_X86_64=a4a731ad9a906c36764287a57a4f8891f13b77577896a6120fc7bff4d1e46d3e
ARG PNPM_SHA256_AARCH64=598e954c7f69376a60f9735bd7cadf0bed82779723bc028a5370179c607b0df3

ADD https://registry.npmjs.org/@pnpm/exe.linux-x64/-/exe.linux-x64-${PNPM_VERSION}.tgz /fetch/pnpm-x86_64.tgz
ADD https://registry.npmjs.org/@pnpm/exe.linux-arm64/-/exe.linux-arm64-${PNPM_VERSION}.tgz /fetch/pnpm-aarch64.tgz

RUN set -eu; \
    machine="$(uname -m)"; \
    case "${machine}" in \
      x86_64) pnpm_sum="${PNPM_SHA256_X86_64}" ;; \
      aarch64) pnpm_sum="${PNPM_SHA256_AARCH64}" ;; \
      *) echo "No pnpm is pinned for ${machine}" >&2; exit 1 ;; \
    esac; \
    echo "${pnpm_sum}  /fetch/pnpm-${machine}.tgz" | sha256sum -c -; \
    mkdir -p /opt/pnpm; \
    tar -xzf "/fetch/pnpm-${machine}.tgz" -C /opt/pnpm --strip-components=1 package/pnpm; \
    test -x /opt/pnpm/pnpm

# --- The builder -----------------------------------------------------------------
#
# This FROM line is where the image's version comes from: the Node version in
# it, plus a build counter.
FROM docker.io/library/node:24.22.3-trixie-slim@sha256:4d00acb4bcc42c454c4eb801526f7ad7f772ea3bd4fd168c5cc2e384abcbb9d4

COPY --from=fetch /opt/pnpm/pnpm /usr/local/bin/pnpm

# The version the image was built with, for whatever wants to check it
# without running anything.
ARG PNPM_VERSION=12.24.0
ENV PNPM_VERSION=${PNPM_VERSION}

# A build keeps what it fetches out of the source folder mounted at /work,
# unless a folder is mounted here to keep it between runs.
ENV PNPM_HOME=/pnpm
ENV PNPM_CONFIG_STORE_DIR=/pnpm/store

# Nothing published in the last two weeks is used: 20160 minutes. pnpm holds
# to this when it writes a lockfile, and checks a lockfile it is given
# against it before it installs anything from it. A release that young has
# not had time to be found out if it is bad.
ENV PNPM_CONFIG_MINIMUM_RELEASE_AGE=20160

# Lockfiles are taken as they are, never quietly rewritten.
ENV CI=true

# The pnpm here is the one pinned above. It does not go looking for a newer
# one, and does not suggest fetching one.
ENV PNPM_CONFIG_UPDATE_NOTIFIER=false

WORKDIR /work
