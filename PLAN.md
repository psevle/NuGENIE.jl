# NuGENIE.jl — Project Plan

A Julia front end for the [GENIE](https://github.com/GENIE-MC/Generator) neutrino event generator.

This is a living document. Tick the boxes as tasks are completed, and record changed decisions in the [changelog](#15-changelog).

- **Started:** 2026-11-05 (design discussion)
- **Repository created:** 2026-12-02
- **Last updated:** 2026-12-11 (P0 and M0 done; next: M1)

---

## Contents

1. [Working agreement](#1-working-agreement)
2. [Name](#2-name)
3. [Goal and scope](#3-goal-and-scope)
4. [Why this project](#4-why-this-project)
5. [Background: how GENIE is used](#5-background-how-genie-is-used)
6. [Architecture](#6-architecture)
7. [Planned API (sketch)](#7-planned-api-sketch)
8. [Package layout](#8-package-layout)
9. [Roadmap](#9-roadmap)
10. [Testing strategy](#10-testing-strategy)
11. [Pitfalls and risks](#11-pitfalls-and-risks)
12. [Open decisions](#12-open-decisions)
13. [First steps](#13-first-steps)
14. [References](#14-references)
15. [Changelog](#15-changelog)

---

## 1. Working agreement

**The most important rule of this project: the author writes all the code.**

Claude:
- gives directions: what to do next, which file, what goes in it, which concepts to learn, and which pitfalls to avoid
- describes code in words, function signatures or pseudo-code
- shows code only in chat, never in the repository. On request (the practice since M0.4) this includes complete drafts of whole files, verified in a scratch copy first, which the author then types in
- reviews the author's code and reports findings in chat, without applying fixes
- edits only `PLAN.md` and `CLAUDE.md`, and only when asked. Anything else only with the author's explicit permission for that one change (so far: the M0.4d fixture README and the M0.7 doc fixes, `de8947d`)

The author writes everything else: source, tests, `Project.toml`, CI, Dockerfiles, scripts.

The rule is also recorded in `CLAUDE.md`, which is kept local and git-ignored, so every Claude session in this repo follows it.

**Per-task loop**
1. Pick the next unchecked task (e.g. `M0.1`).
2. Ask Claude for directions: concepts, files, signatures, test cases, documentation to read.
3. Write the code and tests.
4. Ask Claude for a review, then fix what you agree with.
5. Commit, tick the box, and update this plan if a decision changed.

---

## 2. Name

**Chosen:** `NuGENIE.jl`, used as `using NuGENIE`. Renamed from `GENIEInterface.jl` on 2026-12-02, before any code existed.

**Why `NuGENIE`**
- Short and readable.
- The `Nu` prefix marks it as neutrino software, in line with NuWro, NuHepMC and NuSTEC.
- It's a unique search term, so it's never confused with the Genie web framework.
- Small downside: it could be misread as "new GENIE". The README's first line should say plainly that this is a Julia front end for the GENIE neutrino event generator.

**Why not `GENIE.jl`** (checked 2026-12-02):
- Julia's General registry already has `Genie`, the web framework, plus 17 related `Genie*` packages. Names that differ only by capitalisation count as clashes.
- The registry would store both packages at `G/Genie` and `G/GENIE`, which are the same folder on macOS and Windows file systems.
- A GitHub search for "GENIE.jl" returns only web-framework results, so users would struggle to find us.

**Other candidates considered** (all unused in the registry and on GitHub, 2026-12-02):
- `GENIEInterface.jl`: descriptive, but long and bland, and some Julia `*Interface` packages contain only trait definitions.
- `GENIEMC.jl`: matches the upstream `GENIE-MC` GitHub organisation, but the all-caps run is hard to read and "MC" is vague.
- `GENIEGenerator.jl`: GENIE's own product name, but long, and it sounds like the generator itself rather than a front end.

**Rejected**
- `NuGen`: a neutrino generator called NuGen already exists (IceCube), so it would be confusing.
- `Lamp.jl`: a GitHub repo of that name already exists, and it's about the Genie.jl web framework.
- `GenieMC`: only two letters away from `Genie`, so it risks the registry's similarity check and search confusion.

**Reserved:** `NuEvents.jl`, for the later generator-neutral package (NuHepMC reading plus a shared event model; see M4.2).

**Check (2026-12-02):** `NuGENIE` is unused in the General registry, and no GitHub repo has that name.

---

## 3. Goal and scope

**Goal:** make GENIE easy, reproducible and fast to use from Julia, covering:
- cross sections from splines
- running GENIE
- reading its output
- analysing events

The pure-Julia parts should work with no GENIE installed.

**In scope**
- Reading GENIE spline XML files and output files (`gst`, `rootracker`; later NuHepMC).
- Driving GENIE's command-line tools (`gmkspl`, `gevgen`, `gntpc`) from typed Julia configurations, with spline caching, parallel jobs and provenance records.
- An event model and analysis helpers: kinematics, topologies, rates, plots.
- Later, an in-process binding through a small C shim: event streaming, cross-section queries, a flux defined as a Julia function, and Reweight knobs.

**Out of scope (for now)**
- Replacing experiment frameworks (LArSoft and similar).
- Re-implementing any GENIE physics.
- Wrapping GENIE's entire C++ API.

**Target users**
- phenomenologists
- students
- people doing quick sensitivity or cross-section studies
- people comparing tunes or generators

Large experiments won't switch early, so the design targets these users first.

---

## 4. Why this project

### Useful
- **Removes the setup barrier.** Installing ROOT, Pythia, LHAPDF, log4cpp and GSL, setting environment variables, choosing an XML tune and spending hours generating splines becomes a few function calls.
- **Reproducible by design.** Typed configs, mandatory seeds, cached splines and a provenance file for every run mean every plot can be traced back to the exact command behind it.
- **Cross sections without installing GENIE.** The spline reader alone answers questions like "σ(E) for ν_μ CC on argon under this tune". It also gives flux-averaged cross sections and event-rate estimates.
- **Fast analysis.** Native Julia event loops, multithreading, DataFrames and Makie replace ROOT macros and slow Python loops.
- **Fair comparisons.** A shared event model plus NuHepMC lets you compare GENIE tunes, or GENIE against NuWro and NEUT, on equal footing.
- **Fills a gap in JuliaHEP.** The ecosystem has ROOT.jl, Geant.jl and UnROOT.jl, but no neutrino generator. With this package, a full Julia chain becomes possible: GENIE events → Geant.jl detector simulation → analysis.
- **Teaching.** Notebooks (Pluto/Jupyter) that plot cross sections by channel and explore events.
- **Visibility.** Citable software (a JOSS paper), plus talks at JuliaHEP, HSF and generator meetings.

### Fun
- **Quick wins.** M0 gives plots within days, and every milestone stands on its own.
- **Lots of interesting software in one project:**
  - designing a C interface; `@ccall` and `@cfunction` callbacks into C++
  - multiple dispatch used for real design choices (flux types, backends, generators)
  - zero-allocation event loops and struct-of-arrays data layouts
  - streaming XML parsing
  - cross-compiling binaries with BinaryBuilder
- **The magic moment:** a Julia function acting as the neutrino flux, driving GENIE's C++ event generation inside a Julia session.
- **Physics depth.** Wrapping GENIE teaches its models (QE, MEC, RES, DIS, final-state interactions) and what the tune names mean.
- **Contained risk.** If the in-process layer (M3) fails, M0–M2 are still a complete, useful package.
- **Community.** JuliaHEP is small and welcoming, and the project could later suit a Google Summer of Code (GSoC) student.

### Honest costs
- Upkeep as GENIE versions change.
- M3 is high-risk.
- Early adoption will mostly come from small and medium-sized groups.

---

## 5. Background: how GENIE is used

### The three-step workflow

| Step | Tool | Output | Notes |
|---|---|---|---|
| 1 | `gmkspl` | cross-section splines (XML) | Expensive. One per probe × target × tune |
| 2 | `gevgen` | `gntp.<run>.ghep.root` (tree `gtree`, `NtpMCEventRecord` → `GHepRecord`) | Needs splines, tune, flux, target and seed |
| 3 | `gntpc` | `gst` (flat summary), `rootracker` (flat full record), … | The flat formats are easy to read |

```bash
gmkspl -p 14,-14 -t 1000180400 -e 20 -n 100 --tune AR23_20i_00_000 -o xsec_Ar40.xml
gevgen -n 10000 -p 14 -t 1000180400 -e 0.5,10 -f 'x*exp(-x)' \
       --tune AR23_20i_00_000 --cross-sections xsec_Ar40.xml --seed 1234 -r 100
gntpc -i gntp.100.ghep.root -f gst
```

Flags differ between GENIE versions, so always check `--help` for the installed version.

### Concepts the package must model

- **PDG codes for nuclei** take the form `10LZZZAAAI`: L = number of strange quarks, ZZZ = Z, AAA = A, I = isomer level.
  - Ar40 is `1000180400`, C12 is `1000060120` and O16 is `1000080160`.
  - A free proton target is `1000010010`, a free neutron target `1000000010`.
- **Target mixtures** are written as weighted lists, e.g. `1000080160[0.888],1000010010[0.112]` for water by mass.
- **Tunes** are named like `AR23_20i_00_000` or `G18_10a_02_11b`. The first part is the model configuration and the rest is the tuning.
- **Event generator lists** (`CC`, `NC`, `CCQE`, MEC, …) select which processes are simulated. The valid names come from the install's config files.
- **Flux** can be monoenergetic, a functional form, or a histogram or text file.
- **Geometry** is a point target (what `gevgen` uses), or a ROOT/GDML detector through the `gevgen_fnal`-style apps.
- **Status codes** of particles in the event record (GHEP), all modelled in `GHepStatus` (M0.7):

  | Code | Meaning |
  |---|---|
  | -1 | undefined |
  | 0 | initial state |
  | 1 | stable final state |
  | 2 | intermediate |
  | 3 | decayed |
  | 10 | correlated nucleon |
  | 11 | hit nucleon |
  | 12 | DIS pre-fragmentation hadronic state |
  | 13 | resonance before decay |
  | 14 | hadron in the nucleus |
  | 15 | final-state nuclear remnant |
  | 16 | nucleon-cluster target (MEC) |

- **Splines:**
  - Each spline is named by a key such as `nu:14;tgt:1000180400;N:2112;proc:Weak[CC],QES;`, giving probe, target, hit nucleon and process.
  - GENIE interpolates them with ROOT's `TSpline3` in "not-a-knot" mode, with straight lines next to zero-valued knots and 0 outside the knots (`genie::Spline::Evaluate`). `XSecSpline` reproduces this bit for bit (M0.4c).
  - `gmkspl -n 20` gave 30 knots per spline: GENIE adds knots of its own.
  - Precomputed splines are published for standard tunes.
  - Making free-nucleon splines first and passing them to `--input-cross-sections` speeds up nuclear spline generation.
- **Units:**
  - *Verified in M0.4d (2026-12-07):* the spline XML stores σ in natural units, **GeV⁻² per nucleus**. `gspl2root` converts to 10⁻³⁸ cm², and NuGENIE's totals match it to about 7e-16.
  - Conversion: 1 GeV⁻² = 0.3894 mb = 3.894 × 10⁻²⁸ cm².
  - The output files use other units: `gst` `XSec` and rootracker `EvtXSec` are in 10⁻³⁸ cm²; vertices (`vtx*`, `EvtVtx`) are in SI units (m, s); `StdHepX4` is in fm, in the hit nucleus' frame.
- **`gst` variable pairs:** `gst` stores kinematics in two versions:
  - `Q2s`, `Ws`, `xs`, `ys`: as generated, including Fermi motion and off-shellness.
  - `Q2`, `W`, `x`, `y`: "experimental-like", computed from the final state, neglecting Fermi motion and off-shellness.
- **Event-record conventions** (found in M0.5–M0.7):
  - rootracker `StdHepFm/Lm/Fd/Ld` are 0-based indices, with -1 for "none". `Particle` stores them as 1-based `UnitRange`s (empty `1:0` for none).
  - GENIE's pseudo-particles have PDG codes from 2000000000: 2000000001 (DIS hadronic system), 2000000002 (hadronic blob), 2000000200–202 (MEC nucleon pairs nn/np/pp, also `gst` `hitnuc` for MEC).
  - **DIS string fragmentation:** hadrons have two mothers (the quark and the diquark), but GENIE lists them as daughters of the first mother only. The invariant that holds is "each particle is among its *first* mother's daughters".
  - `EvtCode` (rootracker) is the interaction in the same format as a spline name, so an event's own spline can be looked up with `set[ev.interaction]`.

---

## 6. Architecture

The package has four layers, built in order of risk. Each layer works without the ones above it.

| Layer | Contents | Needs GENIE? | Risk | Milestone |
|---|---|---|---|---|
| **0. Pure Julia** | PDG and nuclear codes, targets, units, spline XML reader, `gst`/`rootracker` readers, basic event types | No | Low | M0 |
| **1. Command-line orchestration** | Typed configs → `gmkspl`/`gevgen`/`gntpc` commands. Finds the install, sets the environment, caches splines, runs parallel jobs, records provenance | Yes, as separate programs | Low | M1 |
| **2. Analysis** | Event collections, selectors, kinematics, topologies, rates, plots, comparisons | No | Low | M2 |
| **3. In-process binding** | C shim: event streaming, σ/dσ queries, Julia flux callbacks, Reweight | Yes, loaded into Julia | **High** | M3–M4 |

**Design principles**
1. **The pure-Julia parts never need GENIE.** Readers and analysis code work on files alone.
2. **One GENIE per process.** GENIE relies on global singletons. In M1, GENIE runs as separate processes. In M3, parallelism means separate Julia worker processes, never threads.
3. **Typed, validated configurations.** Errors are caught when a config is built, not halfway through a GENIE run.
4. **Transparency.** Every config can print the exact shell command it will run, and there is a dry-run mode.
5. **Reproducibility.** Seeds are mandatory, cache keys are content hashes, and every run writes a provenance record.
6. **Swappable backends.** The command-line route and the native shim both implement one `AbstractGenerator` interface, so user code doesn't change when switching.
7. **Optional heavy dependencies.** Plotting (Makie) and export (Arrow) live in package extensions under `ext/`, so they load only when the user loads those packages.

**Why a small C shim instead of wrapping all of GENIE (M3)**
- GENIE's API is large and full of global singletons. Auto-wrapping it with WrapIt + CxxWrap (as Geant.jl and ROOT.jl do) means a lot of upkeep.
- A small `extern "C"` library called with `@ccall` gives a stable binary interface, can be packaged later as `GENIE_jll`, and keeps the Julia side ordinary.
- Move to WrapIt only if users need broad API access.

Shim API sketch (a design sketch only; the author writes the real one in M3):

```c
genie_ctx* genie_init(const char* tune, const char* splines, uint32_t seed);
int    genie_set_targets(genie_ctx*, int n, const int* pdg, const double* wgt);
int    genie_set_flux_hist(genie_ctx*, int probe, int n, const double* edges, const double* vals);
int    genie_set_flux_callback(genie_ctx*, double (*phi)(int pdg, double E, void*), void*);
int    genie_next_event(genie_ctx*, genie_event_buf* out);   // flat arrays: pdg, status, p4, mothers
double genie_xsec(genie_ctx*, int probe, int tgt, int proc, double E);
```

---

## 7. Planned API (sketch)

This shows the feel of the API only; the author designs the final names and signatures while implementing. Lines marked `# M0` exist now (2026-12-11), under these names.

```julia
using NuGENIE

tune = Tune("AR23_20i_00_000")
ar40 = Nucleus(18, 40)                        # M0: pdgcode(ar40) == 1000180400
xs   = splines(tune; probes=[:numu, :numubar], targets=[ar40], emax=20.0)  # download or generate, cached
                                              # M0: SplineSet("file.xml") reads an existing file
σ    = totalxsec(xs, :numu, ar40; current=:CC)  # M0
to_1e38cm2(σ(2.0))                            # M0: σ is in GeV⁻²; shown in 1e-38 cm²

cfg = GenerationConfig(probe=:numu, target=ar40, tune=tune,
                       flux=HistFlux(edges, counts), nevents=100_000, seed=42)
run    = generate(cfg; jobs=8)                 # GenieRun: files + provenance
events = readevents(run)                       # lazy iterator of Event
df     = DataFrame(summarytable(run))          # gst-like flat table
cc0pi  = filter(is_cc0pi, events)
```

Core data types, as built in M0:
- `@enum GHepStatus` (all 12 GENIE codes, with their GENIE values).
- Current and process are **Symbols** in `InteractionKey` (`:CC`, `:NC`, …; `:QES`, `:MEC`, `:RES`, `:DIS`, `:COH`, …), not enums: they mirror GENIE's own names and stay open to processes added later (decision 10).
- `InteractionKey`: probe, target, hit nucleon, hit quark (and whether it is a sea quark), current, process, exclusive channel.
- `Particle`: pdg, status, four-momentum (`LorentzVector{Float64}` from LorentzVectorHEP.jl), mothers and daughters as 1-based ranges.
- `Event`: number, interaction (an `InteractionKey`, giving probe, target, hit nucleon, current and process), cross section (GeV⁻²), weight, vertex, particles.

---

## 8. Package layout

Each entry is tagged with the milestone that creates it.

```
NuGENIE.jl/
├── Project.toml                   P0  name, uuid, version, deps, compat
├── README.md                      P0  first line: "Julia front end for the GENIE neutrino generator"
├── LICENSE                        P0
├── PLAN.md                        —   this file
├── CLAUDE.md                      —   working agreement for Claude (local, git-ignored)
├── .gitignore                     P0  CLAUDE.md, Manifest.toml, docs/build/, .claude/worktrees/, large outputs
├── .github/workflows/
│   ├── CI.yml                     P0  unit tests on push/PR (Linux + macOS)
│   ├── Docs.yml                   P0  build and deploy docs
│   ├── Integration.yml            M1  nightly, runs GENIE in the container
│   └── TagBot.yml, CompatHelper.yml   M2
├── src/
│   ├── NuGENIE.jl                 P0  module: includes and exports
│   ├── pdg.jl                     M0  particle and nuclear codes, aliases
│   ├── targets.jl                 M0  TargetMix, GENIE target strings
│   ├── units.jl                   M0  module NuGENIE.Units: constants, to_1e38cm2/from_1e38cm2
│   ├── splines/
│   │   ├── keys.jl                M0  spline name → InteractionKey
│   │   ├── xml.jl                 M0  streaming reader (merge/filter later)
│   │   ├── interpolation.jl       M0  XSecSpline: GENIE's TSpline3 interpolation, bit for bit
│   │   ├── splineset.jl           M0  SplineSet lookup, totalxsec
│   │   ├── cache.jl               M1  content-hashed spline cache
│   │   └── generate.jl            M1  gmkspl job splitting and merging
│   ├── io/
│   │   ├── trees.jl               M0  AbstractTreeFile: shared lazy-tree and Tables.jl code
│   │   ├── gst.jl                 M0  GSTFile
│   │   ├── rootracker.jl          M0  RooTrackerFile
│   │   └── nuhepmc.jl             M4  (or a separate package)
│   ├── events/
│   │   ├── types.jl               M0  GHepStatus, Particle, Event, readevents
│   │   ├── collection.jl          M2  struct-of-arrays EventCollection
│   │   ├── selectors.jl           M2
│   │   ├── kinematics.jl          M2
│   │   └── topology.jl            M2
│   ├── config.jl                  M1  SplineConfig, GenerationConfig, ConvertConfig, flux types
│   ├── run/
│   │   ├── locate.jl              M1  GENIEInstall discovery and introspection
│   │   ├── env.jl                 M1  per-command environment
│   │   ├── backends.jl            M1  Local / Container / Slurm
│   │   ├── cli.jl                 M1  config → Cmd
│   │   ├── jobs.jl                M1  generate(): split, run, collect
│   │   └── provenance.jl          M1
│   ├── rates.jl                   M2
│   └── native/                    M3  @ccall bindings to the C shim
├── ext/
│   ├── NuGENIEMakieExt.jl         M2  plot recipes
│   └── NuGENIEArrowExt.jl         M2  Arrow export
├── test/
│   ├── runtests.jl                P0
│   ├── fixtures/                  P0  tiny real GENIE files + make_fixtures.sh + README.md
│   │                              M0  + GENIE reference values (make_references.sh, dump_*.C)
│   ├── test_*.jl                  M0+
│   └── integration/               M1  needs GENIE; opt-in
├── docs/
│   ├── Project.toml, make.jl      P0
│   └── src/ (index.md, api.md, tutorials/cross_sections.md)    M0+
├── containers/
│   └── Dockerfile                 P0  pinned GENIE release + dependencies
└── deps/genie_c/                  M3  include/genie_c.h, src/genie_c.cpp, CMakeLists.txt
```

---

## 9. Roadmap

### Overview

| Phase | Goal | GENIE at runtime? | Rough effort (part-time, guess) | Release | Status |
|---|---|---|---|---|---|
| **P0** Setup | Contacts, skeleton, a working GENIE, test fixtures | No (needed once, for fixtures) | ~1 wk | — | ✅ 2026-12-04 (P0.1 deferred, P0.8 open) |
| **M0** Pure-Julia core | Cross sections and events without GENIE | No | 1–2 wk | v0.0.x | ✅ 2026-12-11 |
| **M1** Command-line orchestration | Generate events from Julia | Yes (as programs) | 3–4 wk | v0.0.x | next |
| **M2** Analysis | Physics helpers, rates, plots, tutorials | No | 2–3 wk | **v0.1, registered** | |
| **M3** C shim | Streaming, σ queries, Julia flux | Yes (loaded in-process) | 6–10 wk | v0.2 | |
| **M4** Ecosystem | Reweight, NuHepMC, `GENIE_jll`, other generators | Mixed | ongoing | → v1.0 | |

M0–M2 (the core) take about 2 months part-time. M3 is optional research work.

### P0 — Setup (about 1 week)

**Learning focus:** how a Julia package is put together; `]dev`/`]test`; CI; Documenter; containers.

- [ ] **P0.1 Make contact.** *Deferred by the author (2026-12-02); revisit before M1.5 (spline downloads) and M2.10 (announcement).*
  - GENIE developers:
    - interest in a Julia front end
    - permission to download precomputed splines programmatically
    - licence terms for redistributing binaries later
    - interest in hosting the C shim upstream
  - JuliaHEP (Slack/Discourse): WrapIt, BinaryBuilder, ROOT_jll, and whether the repo could later move to their organisation.
- [x] **P0.2 Write the package skeleton by hand.** This teaches what each file does. *Done 2026-12-02: `julia = "1.10"` (the LTS); Aqua and Test as test-only dependencies.*
  - `Project.toml`: name, `uuid` (from `using UUIDs; uuid4()`), authors, version `0.0.1`, and `[compat]` with `julia = "<minimum version>"`.
  - `src/NuGENIE.jl`: an empty `module NuGENIE … end`.
  - `test/runtests.jl`: a `@testset` that loads the module.
  - `.gitignore`: already lists `CLAUDE.md`; add `Manifest.toml` (packages don't commit it), `docs/build/`, `.claude/worktrees/` and large GENIE outputs.
  - `LICENSE`: MIT is suggested.
  - `README.md`: one-line description, status, and a link to this plan.
  - Check: `]dev .` and `]test NuGENIE` both work.
- [x] **P0.3 GitHub remote.** Public from the start:
  `gh repo create NuGENIE.jl --public --source . --remote origin --push`.
  *Done 2026-12-02: <https://github.com/psevle/NuGENIE.jl>.*
- [x] **P0.4 CI.** `.github/workflows/CI.yml` runs the tests on Ubuntu and macOS for the minimum supported Julia and the latest release (look at `julia-actions/setup-julia`, `julia-buildpkg` and `julia-runtest`). Add Aqua.jl checks to the tests.
  *Done 2026-12-02:*
  - Matrix `lts`/`1` × `ubuntu-latest`/`macos-latest`.
  - `actions/checkout@v7`, `setup-julia@v3`, `cache@v3`, `julia-buildpkg@v1`, `julia-runtest@v1`.
  - `Aqua.test_all` runs in the test suite.
- [x] **P0.5 Docs skeleton.**
  - Documenter files: `docs/Project.toml`, `docs/make.jl`, `docs/src/index.md`.
  - `.github/workflows/Docs.yml` to build and deploy.
  - *Done 2026-12-02:*
    - Live at <https://psevle.github.io/NuGENIE.jl/dev/>, served from the `gh-pages` branch.
    - Pages: `index.md` plus `api.md` (`@autodocs`).
    - The docs environment points at the package with `[sources] NuGENIE = {path = ".."}`.
    - Local preview: `servedocs()` from LiveServer, installed in the default environment.
    - Later: tagged releases need a `DOCUMENTER_KEY` deploy key so their docs build (see M2.10).
- [x] **P0.6 A working GENIE in a container.**
  - `containers/Dockerfile`: a pinned GENIE **release tag** (not the development branch), ROOT, Pythia (check which version the release needs), LHAPDF, log4cpp, GSL and libxml2.
  - Build it, then smoke-test `gmkspl`, `gevgen` and `gntpc`.
  - Optional: a native install as well.
  - *Done 2026-12-03 (`bbfc65d`):*
    - **Stack:**
      - GENIE `R-3_08_00` (released 2026-11-07)
      - ROOT 6.34.00 (`rootproject/root:6.34.00-ubuntu24.04`, with MathMore/GSL)
      - Pythia 8.318 (built from source; GENIE 3.08 uses Pythia 8 by default and Pythia 6 is off)
      - LHAPDF 6.5.6 (built from source)
      - log4cpp 1.1.3 and rsync from apt
    - **LHAPDF is required, not optional:** GENIE 3.08 doesn't compile without it (upstream issue [#441](https://github.com/GENIE-MC/Generator/issues/441)). No PDF data sets are installed; the standard tunes use the built-in GRV98LO PDF.
    - **Architecture:** ROOT's Ubuntu binaries are x86_64 only, so the image is `linux/amd64`. On Apple Silicon it runs through Rosetta (Colima with `--vz-rosetta`; pass `--platform linux/amd64`).
    - **Image:** `nugenie/genie:3.08.00`, 4.77 GB (3.94 GB of it is the ROOT base). First build about 15 min under Rosetta.
    - **Smoke test:** ν_μ CCQE on ⁴⁰Ar, `AR23_20i_00_000`, `--seed 1234`, 1000 events at 1 GeV. All three formats were produced (`ghep`, `gst`, `gtrac`).
      - `gmkspl` with 15 knots took about **28 min**: it's single-threaded, the Nieves CCQE model is expensive, and Rosetta adds overhead.
      - `gevgen` took 45 s.
    - **Reproducible:** two independent builds and runs gave a byte-identical spline XML and identical events.
    - Native install: not done. conda-forge has ROOT, Pythia8, log4cpp and LHAPDF for `osx-arm64`, if it's ever needed.
- [x] **P0.7 Test fixtures.** Store them in `test/fixtures/`:
  - a tiny spline file (2 channels, ~20 knots)
  - ~1,000-event `gst` and `rootracker` files
  - `make_fixtures.sh`, the exact commands that recreate them
  - `README.md`, recording GENIE version, tune and seed

  Keep each file under about 1 MB.
  *Done 2026-12-04 (`5f58a2a`):*
  - GENIE 3.08.00, tune `G18_02a_00_000`, target ¹⁶O, `--seed 1234`, flux `x*exp(-x)` from 0.5 to 10 GeV, generator list `CC`.
  - `xsec_O16_CCQE_tiny.xml` (2 splines × 30 knots), `xsec_O16_numu_CC.xml` (all 46 ν_μ CC splines), and 1000 events as `ghep`, `gst` and `gtrac` (all under 1 MB).
  - `make_fixtures.sh` takes about 45 min under Rosetta; the CC spline dominates.
  - *Added in M0.4d (2026-12-07):* GENIE reference values for the validation tests: `Spline::Evaluate` at 60 energies for all 46 splines, and `gspl2root`'s `tot_cc`, made by `make_references.sh` with `dump_splines.C`/`dump_graph.C`.
  - Recreated ROOT files hold identical events but differ by a few hundred bytes (timestamps, unique IDs), so regenerate them only on purpose.
- [ ] **P0.8 Read up.**
  - GENIE Physics & User Manual: running `gevgen`, `gmkspl`, `gntpc` output formats, tunes.
  - `--help` for each tool.
  - Julia Pkg docs: "Creating packages".

**Done when:** CI is green, docs build, the container produces all three file types, and the fixtures are committed.
*Met 2026-12-04.*

### M0 — Pure-Julia core (1–2 weeks)

**Learning focus:** structs and parametric types, multiple dispatch, enums, string parsing, streaming XML, the Tables.jl interface, `@testset`.

- [x] **M0.1 Particle and nuclear codes** (`src/pdg.jl`, `test/test_pdg.jl`)
  - `Nucleus(Z, A)` (optionally L and I) ↔ integer code.
  - Functions: `pdgcode(::Nucleus)`, `Nucleus(code::Integer)`, `isnucleus(code)`.
  - Aliases: `:numu => 14`, `:numubar => -14`, `:nue`, `:nuebar`, `:nutau`, `:nutaubar`, `:H1`, `:C12`, `:O16`, `:Ar40`.
  - Tests:
    - round-trip conversions
    - the free proton/neutron target codes
    - invalid codes raise clear errors
  - Optional: Corpuscles.jl for particle names and masses.
  - *Done 2026-12-04 (`b08f5ac`):* `Nucleus(Z, A, L=0, I=0)` validates in its inner constructor, so every `Nucleus` is valid; `Nucleus(code)`, `Nucleus(:O16)`, `pdgcode`, `isnucleus`, `PARTICLE_ALIASES`. Corpuscles.jl not used.
- [x] **M0.2 Target mixtures** (`src/targets.jl`)
  - `TargetMix` holding (nucleus, weight) pairs.
  - Check the weights are positive and sum to 1 (or normalise them, and document which).
  - Render to GENIE's `-t` string format.
  - Constants such as `WATER`.
  - *Done 2026-12-04 (`e060a43`):*
    - Weights are **mass fractions**, as GENIE's `gevgen -t` reads them (each becomes a density-weighted path length in `GMCJDriver`). GENIE itself checks nothing: it doesn't normalise, and silently drops a repeated nucleus.
    - Weights must be positive and sum to 1 (within 1e-6), or be rescaled with `normalize=true`. Each nucleus may appear once; components are sorted by PDG code.
    - `targetstring(mix)` renders the `-t` string. `WATER` is built from atomic masses (O 15.999, H 1.008): mass fractions 0.8881 and 0.1119.
- [x] **M0.3 Units** (`src/units.jl`)
  - GeV⁻² ↔ cm², with 10⁻³⁸ cm² as the display unit.
  - Decide between plain `Float64` with documented units and Unitful.jl (see §12).
  - *Done 2026-12-04 (`1b7c58f`):* plain `Float64` in GENIE's natural units (GeV, GeV⁻²). The constants (`GeV`, `MeV`, `cm`, `fm`, `barn`, …) live in the submodule `NuGENIE.Units`, so they don't clash with user variables; `to_1e38cm2`/`from_1e38cm2` are exported. Decision 7 settled.
- [x] **M0.4 Spline XML reader** (`src/splines/keys.jl`, `xml.jl`, `splineset.jl`)
  - First, open a real spline file and study its structure: the root element, per-spline elements, knots, and the energy and cross-section fields.
  - Parse the name string into an `InteractionKey(probe, target, hitnuc, current, process, …)`.
  - Read the file with EzXML's **streaming** reader, because full spline files can be hundreds of MB.
  - `SplineSet`:
    - lookup by key
    - interpolation that matches GENIE's own (look at Interpolations.jl)
    - totals summed over hit nucleons, processes and target-mix weights
  - **Validate against `gspl2root` output.** This settles the units question.
  - *Done 2026-12-07, in four steps:*
    - **M0.4a** (`0e2de0b`): `InteractionKey`, `parse(InteractionKey, s)`, `interactionstring`. Current and process are Symbols (decision 10).
    - **M0.4b** (`a41b0ce`): `readsplinexml` with EzXML's `StreamReader`; reads `.xml` and gzipped `.xml.gz`; returns a `SplineFile` (version, tune, `SplineRecord`s).
    - **M0.4c** (`48fa780`): `XSecSpline`, a reimplementation of GENIE's interpolation (§5) instead of Interpolations.jl, so the numbers are GENIE's own; `SplineSet` (lookup by key or GENIE string); `totalxsec` (per nucleus, or per nucleon Σ wᵢσᵢ/Aᵢ for a `TargetMix`).
    - **M0.4d** (`90009cc`): validation against GENIE. `XSecSpline` matches `Spline::Evaluate` **bit for bit** for all 46 splines at 60 energies each; totals match `gspl2root`'s `tot_cc` to about 7e-16 relative. Units settled: GeV⁻² per nucleus.
- [x] **M0.5 `gst` reader** (`src/io/gst.jl`)
  - Lazy reading through UnROOT, exposed as a Tables.jl source.
  - Document the main branches: `neu`, `tgt`, `hitnuc`, process flags (`cc nc qel mec res dis coh dfr`), `Ev`, `El`, `Q2`, `W`, `x`, `y`, the final-state particle counts, the final-state arrays (`pdgf`, `Ef`, `pxf`, `pyf`, `pzf`) and the vertex.
  - *Done 2026-12-11 (`2c66032`):*
    - `GSTFile(path; branches=nothing)`: a `LazyTree` from UnROOT.jl 0.11, so branches are read only when used; `gst.Ev`, `gst[i]`, iteration, and a Tables.jl source (`DataFrame(gst)` works).
    - Branch names are kept in file order (UnROOT returns them in hash order).
    - `gst` `XSec` matches the splines for all 298 QE and MEC events (within 1e-14; 244 of them bit for bit). The `Q2` vs `Q2s` definitions are in §5.
    - DataFrames is a test-only dependency (`[extras]`/`[targets]`); in `[deps]` it fails Aqua's stale-dependency check.
- [x] **M0.6 `rootracker` reader** (`src/io/rootracker.jl`)
  - Event-level branches: `EvtNum`, `EvtXSec`, `EvtDXSec`, `EvtWght`, `EvtVtx`.
  - Particle arrays: `StdHepN`, `StdHepPdg`, `StdHepStatus`, `StdHepP4`, `StdHepX4`, `StdHepFm/Lm/Fd/Ld`.
  - `EvtCode` is a ROOT string object and may need special handling.
  - Also attempt GENIE's native `ghep` file, and document the failure if it doesn't load.
  - *Done 2026-12-11 (`10055f7`):*
    - `RooTrackerFile(path)`, sharing all its table code with `GSTFile` through `abstract type AbstractTreeFile` (`src/io/trees.jl`).
    - `EvtCode` is read through its text part, `EvtCode/fString`, renamed to `EvtCode`. `EvtFlags` (a ROOT `TBits`) can't be read by UnROOT and is left out.
    - `EvtXSec` matches the splines to below 1e-12 relative.
    - **`ghep` fails, as expected (pitfall 4):** UnROOT reports "Object 'UnROOT.TObjArray' has 47 bytes; expected 3619". Recorded in `test/fixtures/README.md`; NuGENIE reads the `gst` and `rootracker` conversions instead.
- [x] **M0.7 Basic event types** (`src/events/types.jl`)
  - The enums (§7), `Particle` and `Event`; four-vectors via LorentzVectorHEP.jl or StaticArrays.
  - Convert a rootracker entry into an `Event`.
  - *Done 2026-12-11 (`bb26536`, doc fixes `de8947d`):*
    - `@enum GHepStatus::Int32` with GENIE's own values (-1, 0–3, 10–16); `Particle`; `Event`; `Event(rt, i)`; `readevents(rt)` and `readevents(path)`, lazy generators.
    - Four-vectors are LorentzVectorHEP.jl 0.1.8 `LorentzVector`s (decision 11). They take the energy *first*, while GENIE stores (px, py, pz, E).
    - `Event.xsec` is converted to GeV⁻², like the splines, so `ev.xsec == set[ev.interaction](Eν)`.
    - The mother/daughter test exposed the DIS two-mothers quirk (§5).
- [x] **M0.8 Docs and tests**
  - Tutorial `docs/src/tutorials/cross_sections.md`, built from the fixtures.
  - All M0 tests run with no GENIE installed.
  - *Done 2026-12-11 (`00c241a`):*
    - The tutorial is a plain Documenter page with `@example` blocks, run at every docs build, so a broken example fails the Docs workflow. It is live under "Tutorials" on the docs site. Plots wait for M2.6.
    - The home page now says what works.
    - The tests never call GENIE (only `gzip`), and CI has no GENIE: 613 tests in 12 files pass on Julia `lts` and `1`, on Ubuntu and macOS.

**Done when:**
- σ(E) matches `gspl2root` to about 10⁻⁶ relative.
- The fixtures load into a DataFrame.
- The tutorial builds in CI.

*Met 2026-12-11:* σ(E) matches to about 7e-16; `gst` and rootracker load into DataFrames; the tutorial builds in the Docs workflow.

### M1 — Command-line orchestration (3–4 weeks)

**Learning focus:** `Cmd`, `run`, `pipeline`, `addenv`, managing processes with tasks, Preferences.jl, Scratch.jl, hashing (SHA), TOML, error design.

- [ ] **M1.1 Finding the install** (`src/run/locate.jl`)
  - A `GENIEInstall` record: path, `bin/`, `lib/`, config folder, GENIE version, ROOT version (`root-config`), available programs.
  - Read the install's config to list its tunes and valid event-generator lists.
  - Lookup order: explicit argument → `ENV["GENIE"]` / `genie-config` → Preferences.jl → container.
- [ ] **M1.2 Environment** (`src/run/env.jl`)
  - Build `GENIE`, `PATH`, `(DY)LD_LIBRARY_PATH`, `GXMLPATH` and `LHAPATH` **for each command** with `addenv`. Never modify the global `ENV`.
  - On macOS, launch programs directly rather than via `/bin/sh`: macOS strips `DYLD_*` variables when going through system binaries.
- [ ] **M1.3 Backends** (`src/run/backends.jl`)
  - `abstract type AbstractBackend`, with `LocalBackend` and `ContainerBackend(image; runtime=:docker|:apptainer)` (mounts the work folder).
  - The P0.6 image is `linux/amd64`, so on Apple Silicon `ContainerBackend` must pass `--platform linux/amd64`. With Colima, only folders under `$HOME` can be mounted.
  - `SlurmBackend` comes later.
  - One generic `run!(backend, cmd; workdir)`, with dispatch choosing the implementation.
- [ ] **M1.4 Configurations** (`src/config.jl`, `src/run/cli.jl`)
  - `SplineConfig` → `gmkspl`, `GenerationConfig` → `gevgen`, `ConvertConfig` → `gntpc`.
  - Flux types: `Mono(E)`, `Range(emin, emax, expr)`, `HistFlux(edges, values)` (written to the two-column text file `gevgen -f` accepts), `FluxFile(path)`.
  - Validate when the config is built:
    - the tune exists
    - the energy range is inside the spline range
    - the target codes are valid
    - **the seed is mandatory**
  - `show(cfg)` prints the exact shell command, and `dryrun=true` only prints.
  - Reuse M0: `Nucleus` already validates target codes, and `targetstring(::TargetMix)` renders `-t`.
- [ ] **M1.5 Spline cache and generation** (`src/splines/cache.jl`, `generate.jl`)
  - **Cache key:** a hash of GENIE version, tune, generator list, probes, targets, emax and knots.
  - Files live in a Scratch.jl folder, with a TOML manifest beside each spline.
  - Strategies:
    - `:download`: official precomputed splines, checksum-verified.
    - `:generate`: one `gmkspl` job per (probe, target), using free-nucleon splines first via `--input-cross-sections`, merged with `gspladd` (check its usage) or the Julia merger.
  - Resumable after interruption, with progress output.
- [ ] **M1.6 Running jobs** (`src/run/jobs.jl`)
  - `generate(cfg; jobs=N)` splits the events across jobs. Each job gets its own run number and a seed derived deterministically from the master seed.
  - Julia tasks supervise the GENIE processes, so no Distributed.jl is needed here.
  - One log file per job, and retries on failure.
  - Common GENIE errors become clear Julia exceptions: missing spline, unknown tune, config path problems.
  - Returns a `GenieRun`.
- [ ] **M1.7 Provenance** (`src/run/provenance.jl`)
  - A TOML file per run: package version, GENIE version, tune, full commands, seeds, spline hash, host, timing.
  - `readevents(run)` carries this information along.
- [ ] **M1.8 Integration tests** (`test/integration/`, `.github/workflows/Integration.yml`)
  - Opt in with an environment variable (e.g. `NUGENIE_INTEGRATION=1`).
  - Run nightly in CI using the container.
  - Consider publishing the image to `ghcr.io`, so CI pulls it instead of rebuilding it (about 15 min). When CI builds or pulls it:
    - pin the base image by digest;
    - check the sha256 of the downloaded tarballs.

**Done when:**
- An 8-job `generate` reproduces a hand-run `gevgen` with the same seed.
- Splines are reused from the cache on the second run.
- Nightly integration CI is green.

### M2 — Analysis layer (2–3 weeks) → v0.1, registered

**Learning focus:** type stability, `@code_warntype`, BenchmarkTools, struct-of-arrays layouts, threads, package extensions, Makie recipes, Documenter + Literate.

- [ ] **M2.1 `EventCollection`** (`src/events/collection.jl`)
  - Flat particle arrays plus offsets, with per-event views; StructArrays for columns.
  - Lazy, chunked, multi-file iteration, and a multithreaded `mapreduce`. Threads are fine here because this is pure Julia.
- [ ] **M2.2 Selectors** (`src/events/selectors.jl`): `finalstate`, `primary_lepton`, `hadronic_system`, `is_cc`, `is_nc`, `is_qe`, …
- [ ] **M2.3 Kinematics** (`src/events/kinematics.jl`)
  - Q² = −(k − k′)²; ν = E_ν − E_ℓ; W² = M² + 2Mν − Q²; x = Q²/(2Mν); y = ν/E_ν.
  - Transverse kinematic imbalance (TKI), from p_T^μ and p_T^p:
    - δp_T = |p_T^μ + p_T^p|
    - δα_T = arccos(−p_T^μ·δp_T / (|p_T^μ||δp_T|))
    - δφ_T = arccos(−p_T^μ·p_T^p / (|p_T^μ||p_T^p|))
  - Neutrino energy from the quasi-elastic formula, with M′ = M_n − E_b (binding energy as a parameter):
    E_QE = [2M′E_μ − (M′² + m_μ² − M_p²)] / [2(M′ − E_μ + p_μ cosθ_μ)].
  - Calorimetric energy reconstruction.
  - Test against the `gst` columns. Values computed from the final-state four-vectors should match `Q2`, `W`, `x`, `y` (the "experimental-like" ones), not `Q2s`, … (§5). Q² from the rootracker four-vectors already reproduced `gst` `Q2` in M0.7.
- [ ] **M2.4 Topologies** (`src/events/topology.jl`): CC0π, CC1π±, CC1π⁰, CCNπ, NC0π, with **momentum thresholds as a parameter struct**, because every experiment defines them differently.
- [ ] **M2.5 Rates and normalisation** (`src/rates.jl`): `rate(flux, σ, target, exposure)`, normalising generated samples to absolute counts, and flux-averaged cross sections.
  - `TargetMix` weights are **mass fractions** (M0.2), and `totalxsec(set, probe, mix)` is σ per nucleon, Σ wᵢσᵢ/Aᵢ. So a rate is N_A × (target mass in g) × that σ × flux. A user who thinks in number fractions (e.g. "2 H per O") needs a conversion helper, or a clear error message.
- [ ] **M2.6 Plots** (`ext/NuGENIEMakieExt.jl`): FHist.jl histograms, and Makie recipes for σ/E vs E by channel and for kinematic distributions.
- [ ] **M2.7 Comparisons:** `compare(runA, runB, var)` for tune-vs-tune studies.
- [ ] **M2.8 Export** (`ext/NuGENIEArrowExt.jl`): Arrow/Parquet, so Python colleagues can read the output.
- [ ] **M2.9 Tutorials** (Literate.jl, built from the fixtures in CI):
  - cross sections from splines: exists since M0.8 as a plain Documenter page with `@example` blocks; add plots after M2.6. Decide then whether Literate.jl (tutorials also usable as scripts and notebooks) is worth the extra dependency.
  - generating and analysing events
  - a custom flux
  - comparing tunes
- [ ] **M2.10 Release v0.1**
  - Set `[compat]` bounds for every dependency.
  - Add TagBot and CompatHelper workflows.
  - Add a `DOCUMENTER_KEY` deploy key (`DocumenterTools.genkeys`). Tags pushed by TagBot with `GITHUB_TOKEN` don't start other workflows, so without the key the docs for a release are never built.
  - Register by commenting `@JuliaRegistrator register` on GitHub.
  - Announce on JuliaHEP Discourse/Slack and to the GENIE developers.

**Done when:** v0.1 is in the General registry and the tutorials build in CI.

### M3 — In-process C shim (6–10 weeks, high risk)

**Learning focus:** C ABI design, `@ccall`, `@cfunction`, who owns memory and how long it lives, CMake, C++ inheritance (subclassing `GFluxI`), signal handling, shared-library loading.

- [ ] **M3.0 Go/no-go test (about 1 week)** (`deps/spike/`, kept out of the package)
  - Load GENIE's shared libraries into Julia with `Libdl.dlopen`. Check:
    - ROOT signal handlers vs Julia's (the `.rootrc` fix)
    - LLVM symbol clashes (ROOT's interpreter and Julia both embed LLVM)
    - macOS library loading
  - Write down the decision. A "no" still leaves M0–M2 fully useful.
- [ ] **M3.1 Header design** (`deps/genie_c/include/genie_c.h`)
  - Opaque context handle and error codes.
  - Who allocates buffers.
  - Thread-safety notes (none: one context per process).
- [ ] **M3.2 Setup functions:** create the context, set the tune (`RunOpt`), load splines (`XSecSplineList`), seed the random generator (`RandomGen`), and set message thresholds (`Messenger`).
- [ ] **M3.3 Cross-section queries:** total σ(E) per channel using `GEVGDriver`, then dσ at given kinematics.
- [ ] **M3.4 Fixed-energy events:** generate at a set energy with `GEVGDriver`.
- [ ] **M3.5 Flux-driven events:** `GMCJDriver` with `PointGeomAnalyzer` (for target mixes) and a histogram flux.
- [ ] **M3.6 Callback flux:** a `GFluxI` subclass that calls a C function pointer, with a Julia `@cfunction` on the other end.
- [ ] **M3.7 Event buffers:** flat arrays owned by the caller. No ROOT objects cross into Julia and nothing is allocated per event.
- [ ] **M3.8 Build:** `deps/genie_c/CMakeLists.txt`, plus a `build_native()` helper or a Preferences.jl path to an already-built library.
  - Link with `genie-config --libs` **and** `-Wl,--no-as-needed`. Ubuntu 24's linker drops GENIE library dependencies it thinks are unused, but GENIE relies on loading libraries for their side effects (self-registering algorithms). See upstream issue [#570](https://github.com/GENIE-MC/Generator/issues/570).
- [ ] **M3.9 Julia side** (`src/native/`)
  - `NativeGenerator <: AbstractGenerator` with the iterator protocol (`for ev in Iterators.take(gen, 10_000)`).
  - A guard against using more than one context per process; Distributed.jl workers for parallel runs.
- [ ] **M3.10 Tests:** native vs command-line output compared **statistically** (χ²/KS). Exact event-by-event equality may fail because random-number usage can differ.

**Done when:**
- Streaming throughput is at least as good as the command-line route.
- σ queries match the splines.
- A Julia function drives event generation as the flux.

### M4 — Ecosystem (ongoing → v1.0)

- [ ] **M4.1 GENIE Reweight** (a separate GENIE package): expose the systematic knobs through the shim and return per-event weights for each variation.
- [ ] **M4.2 NuHepMC:** a reader and writer, probably as a separate generator-agnostic package (name reserved: `NuEvents.jl`), so NuWro, NEUT, MARLEY and ACHILLES can be backends behind the same interface.
- [ ] **M4.3 `GENIE_jll`** via BinaryBuilder/Yggdrasil, Linux first, so `]add NuGENIE` works with no manual install.
- [ ] **M4.4 Geometry:** ROOT/GDML detectors through the `gevgen_fnal`-style drivers, if users ask for it.
- [ ] **M4.5 JOSS paper** so the package is citable.

### Continuous practices

- Every feature comes with tests and a documentation snippet.
- Keep a compatibility table of supported GENIE and ROOT versions, tested in CI.
- Stay at v0.x until the M3 API settles, then follow semantic versioning.
- Keep a changelog in the README or a `CHANGELOG.md`.

---

## 10. Testing strategy

| Level | What | Needs GENIE? | When |
|---|---|---|---|
| Unit | Readers, parsers, kinematics, configs → command strings (compared as strings) | No (uses `test/fixtures/`) | Every push |
| Integration | Real `gmkspl`/`gevgen`/`gntpc` runs in the container; same seed reproduces `gevgen` output | Yes (container) | Nightly, opt-in locally |
| Physics validation | σ(E) vs `gspl2root`; distributions vs published GENIE plots; native vs command-line agreement | Yes | Before each release |

Use Aqua.jl for package-quality checks; JET.jl is optional, for type-stability checks.

**Pattern from M0:** GENIE's own numbers are computed once in the container, committed as reference files next to the fixtures (`make_references.sh`), and compared in the unit tests (`test_genie_reference.jl`). The physics validation then runs on every push without GENIE. Remake the references whenever the pinned GENIE version changes.

**Status (2026-12-11):** 613 unit tests in 12 files, plus the Docs build, which runs every tutorial example.

---

## 11. Pitfalls and risks

1. **Global singletons.** `RandomGen`, `AlgConfigPool`, `XSecSplineList` and `RunOpt` are process-wide, so only one GENIE can run per process. Parallelise with processes, never threads.
2. **ROOT inside Julia.** ROOT's signal handlers clash with Julia's. ROOT.jl patches this for ROOT_jll, and a self-installed ROOT needs a `.rootrc` change. This affects M3 only.
3. **macOS.**
   - ROOT_jll ships Linux libraries only.
   - Develop GENIE runs in a Linux container (or on a lab machine with CVMFS/Spack).
   - The pure-Julia layers run natively on a Mac.
   - On Apple Silicon the container is `linux/amd64` running through Rosetta, because ROOT's Ubuntu binaries are x86_64 only. That works, but it is slower than native.
4. **GENIE's native event file** (`NtpMCEventRecord`, which holds a `TClonesArray`) defeats UnROOT. *Confirmed in M0.6:* "Object 'UnROOT.TObjArray' has 47 bytes; expected 3619". Read `rootracker` (or later NuHepMC) instead; M1's `generate` must therefore always run `gntpc` as well.
5. **NuHepMC is shared by several generators** (GENIE, NuWro, NEUT, ACHILLES, MARLEY). A Julia reader with a common event model is worth more as its own package.
6. **Units:** *settled in M0.4d.* Spline XML is GeV⁻² per nucleus, but the output files mix units (10⁻³⁸ cm², m, fm; §5). `GSTFile` and `RooTrackerFile` return the files' own units; `Event` converts the cross section to GeV⁻² (like the splines) and keeps the vertex in SI units. Every docstring states the unit.
7. **Naming:** settled (§2).
8. **GENIE version churn:** flags and config layouts change between releases. Pin versions and keep the compatibility table up to date.
9. **Scope creep.** M3/M4 are optional; a solid M0–M2 is already a success.
10. **GENIE build quirks (3.08).**
    - LHAPDF is required even though `configure` lets you disable it ([#441](https://github.com/GENIE-MC/Generator/issues/441)).
    - On Ubuntu 24, external code that links GENIE's libraries needs `-Wl,--no-as-needed` ([#570](https://github.com/GENIE-MC/Generator/issues/570); see M3.8).
11. **Spline generation is slow and single-threaded.** 15 knots of Nieves CCQE on ⁴⁰Ar took about 28 min under Rosetta. To keep it manageable:
    - run one `gmkspl` per (probe, target) in parallel (M1.5);
    - make free-nucleon splines first;
    - prefer downloading precomputed splines;
    - keep test fixtures small.
12. **UnROOT.jl limits** (0.11.12): it can't read `TBits` (rootracker `EvtFlags`), reads a `TObjString` only through its `fString` sub-branch (`EvtCode`), and returns branches in hash order rather than file order. NuGENIE works around all three in `src/io/`. Recheck when UnROOT is updated.
13. **GENIE event-record quirks:** DIS hadrons have two mothers but are listed as daughters of the first only; `gst` has two sets of kinematic variables (`Q2` vs `Q2s`); indices are 0-based with -1 for none (§5). Code that walks the record or compares kinematics must take these into account.

---

## 12. Open decisions

| # | Decision | Options | Recommendation | Status |
|---|---|---|---|---|
| 1 | Name | GENIE.jl / GENIEInterface.jl / NuGENIE.jl / GENIEMC.jl / GENIEGenerator.jl | NuGENIE.jl | ✅ decided 2026-12-02 (renamed from GENIEInterface.jl the same day) |
| 2 | GENIE release to pin | latest stable tag vs older | latest stable release tag; never the development branch | ✅ decided 2026-12-03: `R-3_08_00` |
| 3 | Pythia version | 6 vs 8 | whatever the pinned release supports best | ✅ decided 2026-12-03: Pythia 8.318 (GENIE 3.08's default; Pythia 6 is off) |
| 4 | Where GENIE runs during development | container / native Mac / lab machine | container first | ✅ decided 2026-12-03: Docker container via Colima (amd64 + Rosetta on Apple Silicon) |
| 5 | GitHub hosting | personal account → JuliaHEP later | public personal repo; JuliaHEP later | ✅ decided 2026-12-02: public at `psevle/NuGENIE.jl` |
| 6 | First physics test case | target, energy range, tune | pick one you'll use in real work | open |
| 7 | Units | plain `Float64` + docs / Unitful.jl | plain `Float64` first; consider Unitful at the API edges | ✅ decided 2026-12-04: plain `Float64` in GENIE's natural units (GeV, GeV⁻²); constants in `NuGENIE.Units`; `to_1e38cm2` for display |
| 8 | Minimum Julia version | current LTS / latest | current LTS | ✅ decided 2026-12-02: 1.10 (LTS); CI tests `lts` and `1` |
| 9 | Licence | MIT / other | MIT | ✅ decided 2026-12-02: MIT |
| 10 | Current and process types | `@enum` / Symbols | Symbols | ✅ decided 2026-12-07 (M0.4a): Symbols in `InteractionKey`, mirroring GENIE's names and open to new processes |
| 11 | Four-vectors | LorentzVectorHEP.jl / StaticArrays / own type | LorentzVectorHEP.jl | ✅ decided 2026-12-11 (M0.7): LorentzVectorHEP 0.1.8 (JuliaHEP's type, with `energy`, `mass`, `pt`, …) |
| 12 | Event file read by NuGENIE | `ghep` / `rootracker` / `gst` | `rootracker` for full events, `gst` for summaries | ✅ decided 2026-12-11 (M0.6): `ghep` can't be read (pitfall 4) |

---

## 13. First steps

1. ~~P0.1: message the GENIE developers and post in JuliaHEP.~~ Deferred.
2. ~~P0.2: write the package skeleton by hand.~~ Done 2026-12-02.
3. ~~P0.3–P0.5: GitHub remote, CI and docs.~~ Done 2026-12-02.
4. ~~P0.6: container.~~ Done 2026-12-03.
5. ~~P0.7: fixtures.~~ Done 2026-12-04.
6. ~~M0.1–M0.8: the pure-Julia core.~~ Done 2026-12-04 to 2026-12-11.
7. **Next: M1.1**, `src/run/locate.jl`: find a GENIE install (here the container) and read its version, tunes and generator lists.
8. Before M1.5 (spline downloads): revisit P0.1, contacting the GENIE developers.

---

## 14. References

**GENIE**
- GENIE source: <https://github.com/GENIE-MC/Generator>
- GENIE paper (arXiv:1510.05494): <https://ar5iv.arxiv.org/html/1510.05494>
- GENIE Physics & User Manual (latest edition from the GENIE website)

**NuHepMC**
- NuHepMC paper (arXiv:2310.13211): <https://arxiv.org/abs/2310.13211>
- NuHepMC slides (FNAL): <https://indico.fnal.gov/event/60282/contributions/269466/attachments/168196/225227/NuHepMCforJointMeeting.pdf>

**JuliaHEP and C++ interop**
- ROOT.jl: <https://github.com/JuliaHEP/ROOT.jl>
- ROOT@JuliaHEP2025 slides: <https://indico.cern.ch/event/1488852/contributions/6457795/attachments/3111917/5516476/ROOT@JuliaHEP2025.pdf>
- WrapIt (JuliaHEP2023): <https://indico.cern.ch/event/1292759/contributions/5618593/attachments/2747151/4780397/JuliaHEP2023-WrapIt.pdf>
- HSF GSoC "Julia + HEP C++": <https://hepsoftwarefoundation.org/gsoc/2024/proposal_Julia-HEP-Cpp.html>
- UnROOT.jl: <https://github.com/JuliaHEP/UnROOT.jl>
- CxxWrap.jl: <https://github.com/JuliaInterop/CxxWrap.jl>
- BinaryBuilder: <https://docs.binarybuilder.org>

**Julia packaging**
- Pkg docs, "Creating packages": <https://pkgdocs.julialang.org/v1/creating-packages/>
- Documenter.jl: <https://documenter.juliadocs.org>
- EzXML.jl: <https://github.com/JuliaIO/EzXML.jl>

---

## 15. Changelog

- **2026-11-05:** initial design discussion: four layers, C shim instead of a full wrap, first roadmap (M0–M4).
- **2026-12-02:**
  - Name chosen (`GENIEInterface.jl`); repository created.
  - Plan written up in detail, with P0 added and basic event types moved into M0.
  - Working agreement recorded: the author writes all the code.
  - Renamed to `NuGENIE.jl` (folder, plan and `CLAUDE.md`); `CLAUDE.md` is now kept local and git-ignored.
  - P0.2–P0.5 done: package skeleton, public GitHub repo, CI with Aqua, Documenter site on GitHub Pages. P0.1 deferred.
  - Decisions 5, 8 and 9 settled (public repo, Julia 1.10 LTS, MIT).
- **2026-12-03:**
  - P0.6 done: GENIE 3.08.00 container (ROOT 6.34, Pythia 8.318, LHAPDF 6.5.6), smoke-tested and reproducible.
  - Decisions 2–4 settled (GENIE `R-3_08_00`, Pythia 8, container via Colima).
  - Pitfalls 10–11 added (GENIE build quirks #441/#570; slow single-threaded `gmkspl`).
  - Notes added to M1.3 (`--platform linux/amd64`), M1.8 (publish the image) and M3.8 (`--no-as-needed`).
- **2026-12-04:**
  - P0.7 done: fixtures for ¹⁶O, tune `G18_02a_00_000`, 1000 ν_μ CC events. **P0 complete** (P0.1 deferred, P0.8 open).
  - M0.1–M0.3 done: `Nucleus`/`pdgcode`, `TargetMix` (mass fractions), `NuGENIE.Units`.
  - Decision 7 settled: plain `Float64` in natural units.
- **2026-12-07:**
  - M0.4 done in four steps: `InteractionKey`, the streaming XML reader, `XSecSpline`/`SplineSet`/`totalxsec`, and validation against GENIE (bit for bit vs `Spline::Evaluate`, 7e-16 vs `gspl2root`).
  - Units question settled (pitfall 6): GeV⁻² per nucleus. Decision 10 settled: Symbols for current and process.
  - GENIE reference values added to the fixtures (`make_references.sh`).
- **2026-12-11:**
  - M0.5–M0.8 done: `GSTFile`, `RooTrackerFile` (shared `AbstractTreeFile`), `GHepStatus`/`Particle`/`Event`/`readevents`, and the cross-section tutorial. **M0 complete**: 613 tests, all without GENIE.
  - Pitfall 4 confirmed (`ghep` unreadable); pitfalls 12–13 added (UnROOT limits, event-record quirks).
  - Decisions 11–12 settled (LorentzVectorHEP; rootracker and gst as the event formats).
  - §5 extended: all 12 status codes, `Q2` vs `Q2s`, units of the output files, event-record conventions. §7 and §8 updated to match the code.
  - Working agreement (§1) updated to the practice since M0.4: complete drafts in chat, and Claude edits outside `PLAN.md`/`CLAUDE.md` only with explicit permission.
  - Notes added to M1.4, M2.3, M2.5 (mass fractions) and M2.9.
