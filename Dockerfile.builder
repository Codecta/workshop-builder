# syntax=docker/dockerfile:1.7
# Public Workshop builder image: the compiler and the pinned third-party sources, and nothing of Workshop.
#
# deploy/release/Dockerfile.api starts its build stage FROM this image (build argument BUILDER) and copies the release's
# source into /opt/harness itself, so this image never needs Workshop's source. It replaces, for servers other than
# production, the private workshop-gcc15-build:k1-edf8824d, which also holds a compiled build tree and so cannot be
# published (answer A8 in docs/deployment/workshop-questions.md).
#
# What it holds, and why each part is here:
#   - Ubuntu 24.04 with GCC 15 from the ubuntu-toolchain-r PPA: the API image's runtime libstdc++ comes from the same PPA.
#   - cmake, ninja, ccache, mold, pkg-config and the -dev packages find_package() needs (curl, OpenSSL, libpq, date).
#   - jwt-cpp v0.7.2 installed under /opt/deps (Dockerfile.api passes -DCMAKE_PREFIX_PATH=/opt/deps).
#   - The FetchContent sources under /vendor at the exact commits cmake/Dependencies.cmake pins, so a release build needs
#     no network for them (Dockerfile.api passes -DFETCHCONTENT_SOURCE_DIR_*=/vendor/...).
#   - An empty /opt/harness, where Dockerfile.api copies the release's source.
#
# Build and check (deploy/builder/README.md has the publishing steps):
#   docker build -f deploy/builder/Dockerfile.builder -t workshop-builder:check deploy/builder
#   docker run --rm workshop-builder:check /usr/local/bin/check-builder-clean
FROM ubuntu:24.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update \
 && apt-get install -y --no-install-recommends software-properties-common gpg-agent ca-certificates \
 && add-apt-repository -y ppa:ubuntu-toolchain-r/test \
 && apt-get update \
 && apt-get install -y --no-install-recommends \
    gcc-15 g++-15 cmake ninja-build ccache mold pkg-config git python3 tzdata \
    libcurl4-openssl-dev libssl-dev libpq-dev libhowardhinnant-date-dev \
 && update-alternatives --install /usr/bin/gcc gcc /usr/bin/gcc-15 150 \
 && update-alternatives --install /usr/bin/g++ g++ /usr/bin/g++-15 150 \
 && update-alternatives --install /usr/bin/cc cc /usr/bin/gcc-15 150 \
 && update-alternatives --install /usr/bin/c++ c++ /usr/bin/g++-15 150 \
 && apt-get purge -y software-properties-common gpg-agent \
 && apt-get autoremove -y \
 && rm -rf /var/lib/apt/lists/*
ENV CC=gcc-15 CXX=g++-15

# fetch <directory> <repository> <commit-or-tag> <expected commit>: a shallow fetch of exactly one commit, checked.
COPY fetch-pinned.sh /usr/local/bin/fetch-pinned
COPY check-clean.sh /usr/local/bin/check-builder-clean
RUN chmod 0755 /usr/local/bin/fetch-pinned /usr/local/bin/check-builder-clean

# jwt-cpp v0.7.2 (the same commit deploy/contabo/deploy-api.sh checks).
RUN fetch-pinned /tmp/jwt-cpp https://github.com/Thalhammer/jwt-cpp.git v0.7.2 b0ea29a58fc852a67d4e896d266880c2c63b0c4c \
 && cmake -S /tmp/jwt-cpp -B /tmp/jwt-cpp-build -G Ninja -DCMAKE_INSTALL_PREFIX=/opt/deps \
      -DJWT_BUILD_EXAMPLES=OFF -DJWT_BUILD_TESTS=OFF -DJWT_DISABLE_PICOJSON=ON \
 && cmake --install /tmp/jwt-cpp-build \
 && rm -rf /tmp/jwt-cpp /tmp/jwt-cpp-build

# FetchContent sources, at the pins in cmake/Dependencies.cmake. A pin change there needs a new builder tag here.
RUN fetch-pinned /vendor/json        https://github.com/nlohmann/json.git          v3.12.0 - \
 && fetch-pinned /vendor/blake3      https://github.com/BLAKE3-team/BLAKE3.git     1.8.2   - \
 && fetch-pinned /vendor/httplib     https://github.com/yhirose/cpp-httplib.git    v0.56.0 - \
 && fetch-pinned /vendor/jsoncons    https://github.com/danielaparker/jsoncons.git 9e57e421285422d7aeeb5aa7dc839f6a19121ee6 9e57e421285422d7aeeb5aa7dc839f6a19121ee6 \
 && fetch-pinned /vendor/boost-regex https://github.com/boostorg/regex.git         7760ef2a61d643c1770026f0392b440bdfb5687d 7760ef2a61d643c1770026f0392b440bdfb5687d \
 && find /vendor -name .git -prune -exec rm -rf {} +

RUN install -d /opt/harness /ccache
WORKDIR /opt/harness
LABEL org.opencontainers.image.title="workshop-builder" \
      org.opencontainers.image.description="GCC 15 toolchain and pinned third-party sources for building Workshop releases. Contains no Workshop source or build output." \
      workshop.builder.jwt-cpp="v0.7.2" workshop.builder.compiler="gcc-15"
