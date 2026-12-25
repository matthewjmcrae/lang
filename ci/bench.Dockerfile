# Benchmark image: every toolchain the runtime and compiler-speed suites use, pinned so
# results from different CI runs are comparable (issue #32). Build from the repo root:
#
#   docker build -f ci/bench.Dockerfile -t noria-bench ci
#   docker run --rm -v "$PWD:/work" -w /work noria-bench just bench
#
# Pinning:
# - Base image by digest (ubuntu:24.04 as of 2026-12-18).
# - LLVM/clang by major version: Ubuntu 24.04 ships LLVM 18 (18.1.x; only bug-fix
#   updates arrive within it). Noria's backend and the C++ compiler share it.
# - Rust by exact version via rustup.
# Every run records the exact compiler versions in results.json, so drift is visible.
# Bump any of these on purpose and note it in the PR: absolute times change with them.

FROM ubuntu:24.04@sha256:b70dd3c4c01054b2d52f59986b17a9b070612a0a8eee1bc8a8dde885bd120e18

ARG LLVM_VERSION=18
ARG RUST_VERSION=1.100.1

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LLVM_BIN=/usr/lib/llvm-${LLVM_VERSION}/bin \
    RUSTUP_HOME=/usr/local/rustup \
    CARGO_HOME=/usr/local/cargo
ENV PATH=${CARGO_HOME}/bin:${LLVM_BIN}:${PATH}

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      ca-certificates curl git \
      cmake ninja-build make g++ \
      clang-${LLVM_VERSION} llvm-${LLVM_VERSION} \
      just python3 \
 && rm -rf /var/lib/apt/lists/* \
 && clang --version && opt --version | head -n 2

RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs -o /tmp/rustup-init.sh \
 && sh /tmp/rustup-init.sh -y --no-modify-path --profile minimal --default-toolchain ${RUST_VERSION} \
 && rm /tmp/rustup-init.sh \
 && rustc --version

# The workspace is bind-mounted and owned by the runner user, not root.
RUN git config --system --add safe.directory '*'

# Defaults for the benchmark adapters (see scripts/bench/languages/).
ENV CXX=clang++ \
    RUSTC=rustc
