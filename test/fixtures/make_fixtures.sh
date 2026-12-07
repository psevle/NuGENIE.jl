#!/usr/bin/env bash
# Recreate the NuGENIE.jl test fixtures with the GENIE container (containers/Dockerfile).
#
# Usage (from anywhere):  test/fixtures/make_fixtures.sh
# Needs: Colima running and the image nugenie/genie:3.08.00 built.
# Takes about 45 min on Apple Silicon under Rosetta; the CC spline dominates.
set -euo pipefail

IMAGE="nugenie/genie:3.08.00"
TUNE="G18_02a_00_000"
TARGET="1000080160"     # oxygen-16
SEED="1234"
NEVENTS="1000"

FIXTURES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"   # this folder
REPO="$(cd "$FIXTURES/../.." && pwd)"
WORK="$REPO/output/fixtures"   # scratch: git-ignored, and under $HOME so Colima can mount it
mkdir -p "$WORK"

# Run one GENIE program in the container, with $WORK as its working folder.
genie() {
    docker run --rm --platform linux/amd64 -v "$WORK":/work -w /work "$IMAGE" "$@"
}

echo "1/3 splines: two single-threaded gmkspl jobs in parallel (~45 min)"
genie gmkspl -p 14,-14 -t "$TARGET" -e 10 -n 20 --tune "$TUNE" \
    --event-generator-list CCQE -o xsec_O16_CCQE_tiny.xml > "$WORK/gmkspl_tiny.log" 2>&1 &
pid_tiny=$!
genie gmkspl -p 14 -t "$TARGET" -e 10 -n 20 --tune "$TUNE" \
    --event-generator-list CC -o xsec_O16_numu_CC.xml > "$WORK/gmkspl_cc.log" 2>&1 &
pid_cc=$!
wait "$pid_tiny"
wait "$pid_cc"

echo "2/3 events: $NEVENTS numu CC events on O16, flux x*exp(-x) from 0.5 to 10 GeV"
genie gevgen -n "$NEVENTS" -p 14 -t "$TARGET" -e 0.5,10 -f 'x*exp(-x)' --tune "$TUNE" \
    --event-generator-list CC --cross-sections xsec_O16_numu_CC.xml \
    --seed "$SEED" -r 1 -o numu_O16_CC.ghep.root > "$WORK/gevgen.log" 2>&1

echo "3/3 conversions: gst and rootracker"
genie gntpc -i numu_O16_CC.ghep.root -f gst        > "$WORK/gntpc_gst.log" 2>&1
genie gntpc -i numu_O16_CC.ghep.root -f rootracker > "$WORK/gntpc_rootracker.log" 2>&1

cp "$WORK/xsec_O16_CCQE_tiny.xml" "$WORK/xsec_O16_numu_CC.xml" \
   "$WORK/numu_O16_CC.ghep.root" "$WORK/numu_O16_CC.gst.root" "$WORK/numu_O16_CC.gtrac.root" \
   "$FIXTURES/"
echo "Done. Logs are in $WORK"
ls -l "$FIXTURES"

"$FIXTURES/make_references.sh"
