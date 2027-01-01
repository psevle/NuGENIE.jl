# GENIE neutrino event generator in a container, for NuGENIE.jl development
# and integration tests. All versions are pinned so the image can be rebuilt identically.
#
# Build (from the repo root; amd64 because ROOT's Ubuntu binaries are x86_64 only):
#   docker build --platform linux/amd64 -t nugenie/genie:3.08.00 containers/
# Run:
#   docker run --rm -it --platform linux/amd64 -v "$PWD/output":/work nugenie/genie:3.08.00

# ROOT 6.34 on Ubuntu 24.04 LTS; already has g++, make, GSL (for ROOT MathMore) and libxml2-dev.
# The digest pins its exact contents: a tag can be moved.
FROM rootproject/root:6.34.00-ubuntu24.04@sha256:3b46b2e131ade9b2758f7e28cde783893c3ec376645763ebe415b7f97dad9aa6

# Make a failure inside a pipe fail the build.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# Each download is checked against its SHA-256 hash. Change both together.
ARG PYTHIA8_VERSION=8318
ARG PYTHIA8_SHA256=85dce1e623f91499b2973e3f939bf760b0f745ad4f4eb1bd0fbce2074e2e8f5c
ARG GENIE_TAG=R-3_08_00
ARG GENIE_SHA256=9f3a4e5692f564b56396e401001848042b6552a270c9454cf42441244628d01e

# log4cpp: GENIE's logging library, rsync: used by Pythia's `make install`.
RUN apt-get update \
 && apt-get install -y --no-install-recommends liblog4cpp5-dev rsync \
 && rm -rf /var/lib/apt/lists/*

# Pythia 8: hadronisation and decays (GENIE 3.08 default; Pythia 6 is off by default).
RUN mkdir -p /opt/src && cd /opt/src \
 && curl -fsSL "https://pythia.org/releases/pythia83/pythia${PYTHIA8_VERSION}.tgz" -o pythia.tgz \
 && echo "${PYTHIA8_SHA256}  pythia.tgz" | sha256sum -c - \
 && tar -xzf pythia.tgz \
 && cd "pythia${PYTHIA8_VERSION}" \
 && ./configure --prefix=/opt/pythia8 \
 && make -j"$(nproc)" \
 && make install \
 && rm -rf /opt/src

ENV PYTHIA8DATA=/opt/pythia8/share/Pythia8/xmldoc
ENV LD_LIBRARY_PATH=/opt/pythia8/lib

# LHAPDF 6: parton distribution library. GENIE 3.08 doesn't compile without it
# (HEDISStrucFunc.cxx includes it unconditionally; upstream issue #441).
# From CERN's mirror: lhapdf.hepforge.org only lets browsers download.
ARG LHAPDF_VERSION=6.5.6
ARG LHAPDF_SHA256=6b8b7e38dc26a977a24f5a321215b7054c14a4469d04134d70cb93a860eeeea7
RUN mkdir -p /opt/src && cd /opt/src \
 && curl -fsSL "https://lcgpackages.web.cern.ch/tarFiles/sources/MCGeneratorsTarFiles/LHAPDF-${LHAPDF_VERSION}.tar.gz" -o lhapdf.tgz \
 && echo "${LHAPDF_SHA256}  lhapdf.tgz" | sha256sum -c - \
 && tar -xzf lhapdf.tgz \
 && cd "LHAPDF-${LHAPDF_VERSION}" \
 && ./configure --prefix=/opt/lhapdf --disable-python \
 && make -j"$(nproc)" \
 && make install \
 && rm -rf /opt/src

ENV LD_LIBRARY_PATH=/opt/lhapdf/lib:/opt/pythia8/lib

# GENIE, built in place: $GENIE is the source tree, which also holds the
# config/ and data/ folders GENIE reads at run time.
ENV GENIE=/opt/genie
RUN mkdir -p "$GENIE" \
 && curl -fsSL "https://github.com/GENIE-MC/Generator/archive/refs/tags/${GENIE_TAG}.tar.gz" -o /tmp/genie.tgz \
 && echo "${GENIE_SHA256}  /tmp/genie.tgz" | sha256sum -c - \
 && tar -xzf /tmp/genie.tgz --strip-components=1 -C "$GENIE" \
 && rm /tmp/genie.tgz \
 && cd "$GENIE" \
 && ./configure \
      --disable-lhapdf5 \
      --enable-lhapdf6 \
      --with-lhapdf6-inc=/opt/lhapdf/include \
      --with-lhapdf6-lib=/opt/lhapdf/lib \
      --with-pythia8-inc=/opt/pythia8/include \
      --with-pythia8-lib=/opt/pythia8/lib \
      --with-log4cpp-inc=/usr/include \
      --with-log4cpp-lib=/usr/lib/x86_64-linux-gnu \
      --with-libxml2-inc=/usr/include/libxml2 \
      --with-libxml2-lib=/usr/lib/x86_64-linux-gnu \
 && make -j"$(nproc)"

ENV PATH=/opt/genie/bin:$PATH
ENV LD_LIBRARY_PATH=/opt/genie/lib:/opt/lhapdf/lib:/opt/pythia8/lib

WORKDIR /work
CMD ["bash"]
