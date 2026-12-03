# GENIE neutrino event generator in a container, for NuGENIE.jl development
# and integration tests. All versions are pinned so the image can be rebuilt identically.
#
# Build (from the repo root; amd64 because ROOT's Ubuntu binaries are x86_64 only):
#   docker build --platform linux/amd64 -t nugenie/genie:3.08.00 containers/
# Run:
#   docker run --rm -it --platform linux/amd64 -v "$PWD/output":/work nugenie/genie:3.08.00

# ROOT 6.34 on Ubuntu 24.04 LTS; already has g++, make, GSL (for ROOT MathMore) and libxml2-dev.
FROM rootproject/root:6.34.00-ubuntu24.04

# Make a failed download inside a pipe (curl | tar) fail the build.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

ARG PYTHIA8_VERSION=8318
ARG GENIE_TAG=R-3_08_00

# log4cpp: GENIE's logging library, rsync: used by Pythia's `make install`.
RUN apt-get update \
 && apt-get install -y --no-install-recommends liblog4cpp5-dev rsync \
 && rm -rf /var/lib/apt/lists/*

# Pythia 8: hadronisation and decays (GENIE 3.08 default; Pythia 6 is off by default).
RUN mkdir -p /opt/src && cd /opt/src \
 && curl -fsSL "https://pythia.org/releases/pythia83/pythia${PYTHIA8_VERSION}.tgz" | tar -xzf - \
 && cd "pythia${PYTHIA8_VERSION}" \
 && ./configure --prefix=/opt/pythia8 \
 && make -j"$(nproc)" \
 && make install \
 && rm -rf /opt/src

ENV PYTHIA8DATA=/opt/pythia8/share/Pythia8/xmldoc
ENV LD_LIBRARY_PATH=/opt/pythia8/lib

# LHAPDF 6: parton distribution library. GENIE 3.08 doesn't compile without it
# (HEDISStructFunc.cxx includes it unconditionally; upstream issue $441).
ARG LHAPDF_VERSION=6.5.6
RUN mkdir -p /opt/src && cd /opt/src \
 && curl -fsSL "https://lhapdf.hepforge.org/downloads/?f=LHAPDF-${LHAPDF_VERSION}.tar.gz" | tar -xzf - \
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
 && curl -fsSL "https://github.com/GENIE-MC/Generator/archive/refs/tags/${GENIE_TAG}.tar.gz" \
    | tar -xzf - --strip-components=1 -C "$GENIE" \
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
