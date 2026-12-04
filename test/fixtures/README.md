# Test fixtures

Small, real GENIE outputs used by the unit tests, so the tests run without GENIE.
**Don't edit these files by hand.** Recreate them with `make_fixtures.sh`; tests may
rely on exact numbers in them.

## Files

| File | Contents | Size |
|---|---|---|
| `xsec_O16_CCQE_tiny.xml` | 2 splines (ν_μ on n, ν̄_μ on p; CCQE), 30 knots each | ≈ 5 KB |
| `xsec_O16_numu_CC.xml` | 46 splines: all ν_μ CC channels on ¹⁶O (QE, RES, DIS, charm, MEC, COH) | ≈ 100 KB |
| `numu_O16_CC.ghep.root` | 1000 events, GENIE native format (tree `gtree`) | ≈ 0.9 MB |
| `numu_O16_CC.gst.root` | the same events, summary tree `gst` | ≈ 0.5 MB |
| `numu_O16_CC.gtrac.root` | the same events, rootracker tree `gRooTracker` | ≈ 0.6 MB |

## How they were made

| | |
|---|---|
| GENIE | 3.08.00 (`R-3_08_00`) |
| Container | `nugenie/genie:3.08.00`, from `containers/Dockerfile` (ROOT 6.34.00, Pythia 8.318, LHAPDF 6.5.6) |
| Tune | `G18_02a_00_000` |
| Target | ¹⁶O (`1000080160`) |
| Splines | `gmkspl -e 10 -n 20` (GENIE adds knots: the files have 30 per spline) |
| Events | ν_μ, flux `x*exp(-x)` from 0.5 to 10 GeV, generator list `CC`, `--seed 1234`, run 1 |
| Process mix | QE 241, RES 350, DIS 340, MEC 60, COH 9 (of 1000) |
| Date | 2026-12-04 |

Exact commands: see `make_fixtures.sh`.

## Notes
- The units of the `<xsec>` values in the spline XML are not yet verified (M0.4).
- Recreated ROOT files have identical events but differ by a few hundred bytes
  (ROOT stores a creation time and unique IDs), so git sees them as changed.
  Regenerate only on purpose, e.g. when the pinned GENIE version changes.
