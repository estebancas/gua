# Linux toolchain for building and running wowless on macOS (scripts/setup-wowless.sh
# and scripts/e2e.sh start it). CI runs the same scripts natively on Ubuntu 24.04.
# The apt list matches the e2e job in .github/workflows/ci.yml; both install
# the Python tools from requirements.txt, pinned by hash.
FROM ubuntu:24.04@sha256:562111b88caa79c71391c0c4d3c2114a7d5c35915c20561fd893cb1e07929e6b
ENV DEBIAN_FRONTEND=noninteractive
COPY requirements.txt /tmp/requirements.txt
RUN apt-get update -qq \
  && apt-get install -y -qq --no-install-recommends build-essential git curl ca-certificates \
    zip unzip tar pkg-config autoconf autoconf-archive automake libtool libltdl-dev \
    ninja-build python3 python3-venv bison flex libcurl4 \
  && python3 -m venv /opt/venv \
  && /opt/venv/bin/pip install -q --require-hashes --only-binary :all: -r /tmp/requirements.txt \
  && rm -rf /var/lib/apt/lists/*
ENV PATH=/opt/venv/bin:$PATH
