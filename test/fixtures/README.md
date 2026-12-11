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
| `xsec_O16_numu_CC_genie.txt` | GENIE's own `Spline::Evaluate` for all 46 splines of `xsec_O16_numu_CC.xml`, 60 energies each (knots, midpoints, below and above), GeV⁻² | ≈ 95 KB |
| `xsec_O16_numu_CC_totcc.txt` | `gspl2root`'s `tot_cc` graph for that file: 100 points, 0.01–9.99 GeV, in 10⁻³⁸ cm² | ≈ 4 KB |
| `make_references.sh`, `dump_splines.C`, `dump_graph.C` | make the two reference files above from the committed XML (about a minute) | |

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
| References | `make_references.sh`: `dump_splines.C`; `gspl2root -e 0.01,9.99 -n 101 --event-generator-list CC` and `dump_graph.C` (2026-12-07) |
| Date | 2026-12-04 |

Exact commands: see `make_fixtures.sh` and `make_references.sh`.

## Notes
- Spline `<xsec>` values are in GeV⁻² (natural units) per nucleus. Verified in M0.4d:
  `to_1e38cm2` of NuGENIE's total matches `gspl2root`'s `tot_cc` (10⁻³⁸ cm²) to 1e-15.
- Recreated ROOT files have identical events but differ by a few hundred bytes
  (ROOT stores a creation time and unique IDs), so git sees them as changed.
  Regenerate only on purpose, e.g. when the pinned GENIE version changes.
- `numu_O16_CC.ghep.root` can't be read in Julia: it stores the whole C++ objects
  (`genie::NtpMCEventRecord`), which UnROOT.jl can't decode.
  NuGENIE reads its `gst` and `rootracker` conversions instead.
