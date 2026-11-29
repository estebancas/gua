# Linux toolchain for building and running wowless on macOS (scripts/setup-wowless.sh
# and scripts/e2e.sh start it). CI runs the same scripts natively on Ubuntu 24.04.
# The apt and pip lists match the e2e job in .github/workflows/ci.yml.
FROM ubuntu:24.04@sha256:562111b88caa79c71391c0c4d3c2114a7d5c35915c20561fd893cb1e07929e6b
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update -qq \
  && apt-get install -y -qq --no-install-recommends build-essential git curl ca-certificates \
    zip unzip tar pkg-config autoconf autoconf-archive automake libtool libltdl-dev \
    ninja-build python3 python3-venv bison flex libcurl4 \
  && python3 -m venv /opt/venv \
  && /opt/venv/bin/pip install -q cmake==4.4.5 jinja2==3.1.6 markupsafe==3.0.4 \
  && rm -rf /var/lib/apt/lists/*
ENV PATH=/opt/venv/bin:$PATH
