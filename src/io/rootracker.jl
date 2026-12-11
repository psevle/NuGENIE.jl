# Reading GENIE rootracker files: the full event record, one row per event, made with
#   gntpc -i gntp.<run>.ghep.root -f rootracker
# Read lazily through UnROOT.jl; the table methods are in trees.jl. The branches
# are defined in GENIE's src/Apps/gNtpConv.cxx (ConvertToGRooTracker).
#
# GENIE's native files (gntp.<run>.ghep.root, tree "gtree") can't be read this way:
# they store whole C++ objects (genie::NtpMCEventRecord), which UnROOT.jl can't
# decode. Convert them with gntpc.

const ROOTRACKER_TREE = "gRooTracker"

# Every branch but EvtFlags, a ROOT TBits object that UnROOT can't read. EvtCode is
# a ROOT string object (TObjString), stored in two parts, TObject and fString; only
# the text, fString, is read, under the name EvtCode.
const ROOTRACKER_BRANCHES = [
    "EvtNum", "EvtXSec", "EvtDXSec", "EvtKPS", "EvtWght", "EvtProb", "EvtVtx",
    "StdHepN", "StdHepPdg", "StdHepStatus", "StdHepRescat", "StdHepX4", "StdHepP4",
    "StdHepPolz", "StdHepFd", "StdHepLd", "StdHepFm", "StdHepLm",
    r"^EvtCode/fString$" => s"EvtCode",
]

"""
    RooTrackerFile(path)

A GENIE `rootracker` file: the full event record, one row per event, that
`gntpc -f rootracker` writes (tree `gRooTracker`, files `*.gtrac.root`). It is
read lazily and used like a table, as a [`GSTFile`](@ref) is: `rt.EvtXSec`,
`rt[i]`, `for ev in rt ... end`, `length(rt)`, `DataFrame(rt)`.

Each event lists all its particles, from the initial to the final state, in the
`StdHep` arrays: one entry per particle, `StdHepN` of them.

# Branches

Energies and momenta in GeV. Particles are given by PDG code.

| Branch | Meaning |
|---|---|
| `EvtNum` | event number |
| `EvtCode` | the interaction, as a GENIE string; `parse(InteractionKey, ev.EvtCode)` decodes it |
| `EvtXSec` | cross section of the generated interaction at the neutrino energy, per nucleus, in 10⁻³⁸ cm² |
| `EvtDXSec` | differential cross section for the generated kinematics, in 10⁻³⁸ cm²/Kⁿ |
| `EvtKPS` | the kinematic variables of `EvtDXSec` (GENIE's `KinePhaseSpace_t`) |
| `EvtWght` | event weight (1 for unweighted events) |
| `EvtProb` | event probability (from the cross section, path lengths, …) |
| `EvtVtx` | interaction vertex (x, y, z, t) in detector coordinates, in SI units (m, s) |
| `StdHepN` | number of particles |
| `StdHepPdg` | PDG codes; GENIE's pseudo-particles start at 2000000000 (2000000001: DIS hadronic system before hadronization; 2000000002: hadronic blob; 2000000200–2000000202: nucleon pairs) |
| `StdHepStatus` | GENIE status codes (below) |
| `StdHepRescat` | FSI (rescattering) code, -1 for none |
| `StdHepP4` | four-momenta (px, py, pz, E) in the lab frame |
| `StdHepX4` | four-positions (x, y, z, t) in the hit nucleus' frame, in fm |
| `StdHepPolz` | polarization vectors |
| `StdHepFm`, `StdHepLm` | first and last mother |
| `StdHepFd`, `StdHepLd` | first and last daughter |

Mothers and daughters are given by position in the particle arrays counted from
0, as in GENIE's C++, with -1 for none: add 1 to index a Julia vector.

| Status | Meaning |
|---|---|
| 0 | initial state (the neutrino, the target nucleus) |
| 1 | stable final state: the particles a detector simulation tracks |
| 2 | intermediate |
| 3 | decayed |
| 10 | correlated nucleon |
| 11 | hit nucleon |
| 12 | DIS hadronic system before hadronization |
| 13 | resonance, before its decay |
| 14 | hadron inside the nucleus, before FSI |
| 15 | final-state nuclear remnant |
| 16 | hit nucleon pair (MEC) |

`EvtFlags`, a ROOT `TBits` object, is left out: UnROOT.jl can't read it.

# Examples
```jldoctest
julia> rt = RooTrackerFile(pkgdir(NuGENIE, "test", "fixtures", "numu_O16_CC.gtrac.root"))
RooTrackerFile("numu_O16_CC.gtrac.root", 1000 events, 19 branches)

julia> ev = rt[1];

julia> ev.EvtCode
"nu:14;tgt:1000080160;N:2112;q:1(v);proc:Weak[CC],DIS;"

julia> ev.StdHepPdg[ev.StdHepStatus .== 1]     # the final state: μ⁻, n, π⁺
3-element Vector{Int32}:
   13
 2112
  211
```
"""
struct RooTrackerFile{T<:UnROOT.LazyTree} <: AbstractTreeFile
    path::String
    tree::T
    branches::Vector{Symbol}    # the branch names, in the file order
end

RooTrackerFile(path::AbstractString) =
    RooTrackerFile(String(path), _opentree(path, ROOTRACKER_TREE, ROOTRACKER_BRANCHES)...)
