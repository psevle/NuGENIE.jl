#!/usr/bin/env bash
# Recreate GENIE's reference values for NuGENIE's spline tests, from the committed
# spline file xsec_O16_numu_CC.xml. Takes about a minute.
#
# Usage (from anywhere): test/fixtures/make_references.sh
# Needs: Colima running and the image nugenie/genie:3.08.00 built.
set -euo pipefail

IMAGE="nugenie/genie:3.08.00"
TUNE="G18_02a_00_000"

FIXTURES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"   # this folder
REPO="$(cd "$FIXTURES/../.." && pwd)"
WORK="$REPO/output/references"   # scratch: git-ignored, and under $HOME so Colima can mount it
mkdir -p "$WORK"
cp "$FIXTURES/xsec_O16_numu_CC.xml" "$FIXTURES/dump_splines.C" "$FIXTURES/dump_graph.C" "$WORK/"

# Run one GENIE program in the container, with $WORK as its working folder.
genie() {
    docker run --rm --platform linux/amd64 -v "$WORK":/work -w /work "$IMAGE" "$@"
}

echo "1/3 every spline, evaluated by GENIE's own Spline::Evaluate"
genie root -l -b -q "dump_splines.C(\"xsec_O16_numu_CC.xml\", \"$TUNE\", \"xsec_O16_numu_CC_genie.txt\")" \
    > "$WORK/dump_splines.log" 2>&1

# -e stops at 9.99, not 10: at exactly the last knot GENIE reads past the end of
# ROOT's knot array. -n 101 gives 100 points (gspl2root uses n - 1).
echo "2/3 gspl2root: total CC cross section"
genie gspl2root -f xsec_O16_numu_CC.xml -p 14 -t 1000080160 -e 0.01,9.99 -n 101 \
    --tune "$TUNE" --event-generator-list CC -o totcc.root > "$WORK/gspl2root.log" 2>&1

echo "3/3 the tot_cc graph as text"
genie root -l -b -q 'dump_graph.C("totcc.root", "nu_mu_O16/tot_cc", "xsec_O16_numu_CC_totcc.txt")' \
    > "$WORK/dump_graph.log" 2>&1

cp "$WORK/xsec_O16_numu_CC_genie.txt" "$WORK/xsec_O16_numu_CC_totcc.txt" "$FIXTURES/"
echo "Done. Logs are in $WORK"
ls -l "$FIXTURES"/xsec_O16_numu_CC_*.txt
