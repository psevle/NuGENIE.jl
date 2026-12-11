# Reading GENIE gst files: the flat summary tree, one row per event, made with
#   gntpc -i gntp.<run>.ghep.root -f gst
# Read lazily through UnROOT.jl: a branch is read from disk the first time it is
# used. The branches are defined in GENIE's src/Apps/gNtpConv.cxx (ConvertToGST)

const GST_TREE = "gst"

"""
    GSTFile(path; branches = nothing)

A GENIE `gst` file: the flat summary tree, one row per event, that
`gntpc -f gst` writes. Opening it reads only the file's header; a branch is read
from disk the first time it is used. Give `branches` (names and regular
expressions, e.g. `["Ev", "El", r"^nf"]`) to see only those.

| Use | Gives |
|---|---|
| `gst.Ev` | one branch, as a vector over the events |
| `gst[i]` | event `i`, with fields such as `gst[i].Ev` |
| `for ev in gst … end` | loops over the events |
| `length(gst)` | the number of events |
| `propertynames(gst)` | the branch names, in file order |
| `DataFrame(gst)` | everything, read into memory (any Tables.jl sink works) |

# Main branches

Energies and momenta are in GeV and the vertex in SI units (m, s). Particles are
given by PDG code.

| Branch | Meaning |
|---|---|
| `iev` | event number |
| `neu`, `fspl` | the neutrino and the final-state primary lepton |
| `tgt`, `Z`, `A` | the target nucleus (PDG code 10LZZZAAAI), its Z and A |
| `hitnuc` | the hit nucleon; for MEC the nucleon pair (2000000200 nn, 2000000201 np, 2000000202 pp); 0 if none (COH, IMD, ν-e) |
| `cc`, `nc` | weak charged / neutral current |
| `qel`, `mec`, `res`, `dis`, `coh`, `dfr` | the process: quasi-elastic, meson exchange (2p2h), resonance, deep inelastic, coherent, diffractive |
| `charm` | a charmed hadron was made |
| `Ev` | neutrino energy (lab) |
| `El`, `pl`, `cthl` | lepton energy, momentum and cos θ with respect to the neutrino |
| `pxl`, `pyl`, `pzl` | lepton momentum components |
| `Q2`, `W`, `x`, `y` | kinematics computed from the final state, neglecting Fermi motion and off-shellness |
| `Q2s`, `Ws`, `xs`, `ys` | the same, as generated (with Fermi motion and off-shellness) |
| `nf` | number of final-state particles besides the primary lepton, after FSI (in COH events: the pion and the recoiling nucleus) |
| `pdgf`, `Ef`, `pxf`, `pyf`, `pzf` | their PDG codes, energies and momentum components: one vector of length `nf` per event |
| `pf`, `cthf` | their momenta and cos θ with respect to the neutrino |
| `nfp`, `nfn`, `nfpip`, `nfpim`, `nfpi0` | final-state counts: p + p̄, n + n̄, π⁺, π⁻, π⁰ |
| `nfkp`, `nfkm`, `nfk0`, `nfem`, `nfother` | K⁺, K⁻, K⁰ + K̄⁰, γ and e±, heavier hadrons |
| `ni`, `pdgi`, `Ei`, `resc`, `nip`, … | the same for the primary hadronic system, before FSI (`resc`: FSI code) |
| `vtxx`, `vtxy`, `vtxz`, `vtxt` | interaction vertex in detector coordinates (0 when run without a geometry) |
| `wght` | event weight (1 for unweighted events) |
| `XSec` | cross section of the generated process at `Ev`, per nucleus, in 10⁻³⁸ cm² |
| `DXSec` | differential cross section for the generated kinematics, in 10⁻³⁸ cm²/Kⁿ |

# Examples
```jldoctest
julia> gst = GSTFile(pkgdir(NuGENIE, "test", "fixtures", "numu_O16_CC.gst.root"))
GSTFile("numu_O16_CC.gst.root", 1000 events, 99 branches)

julia> count(gst.qel)                 # quasi-elastic events
241

julia> collect(gst[1].pdgf)           # final-state hadrons of the first event: n, π⁺
2-element Vector{Int32}:
 2112
  211
```
"""
struct GSTFile{T<:UnROOT.LazyTree}
    path::String
    tree::T
    branches::Vector{Symbol}        # the branch names, in file order
end

function GSTFile(path::AbstractString; branches = nothing)
    file = UnROOT.ROOTFile(path)
    haskey(file, GST_TREE) || throw(ArgumentError(
        "no tree \"$GST_TREE\" in $path; a gst file is made with `gntpc -f gst`"))
    tree = branches === nothing ? UnROOT.LazyTree(file, GST_TREE) :
                                  UnROOT.LazyTree(file, GST_TREE, branches)
    # UnROOT orders the branches its own way; keep the order of the file instead
    loaded = propertynames(tree)
    inorder = [Symbol(name) for name in keys(file[GST_TREE]) if Symbol(name) in loaded]
    return GSTFile(String(path), tree, inorder)
end

# gst.Ev gives a branch: getproperty is redefined for that, so inside these methods
# the structure's own fields are reached with getfield instead.
Base.getproperty(gst::GSTFile, name::Symbol) = getproperty(getfield(gst, :tree), name)
Base.propertynames(gst::GSTFile) = getfield(gst, :branches)

Base.length(gst::GSTFile) = length(getfield(gst, :tree))
Base.getindex(gst::GSTFile, i::Integer) = getfield(gst, :tree)[i]
Base.iterate(gst::GSTFile, state...) = iterate(getfield(gst, :tree), state...)

function Base.show(io::IO, gst::GSTFile)
    print(io, "GSTFile(\"", basename(getfield(gst, :path)), "\", ", length(gst),
          " events, ", length(getfield(gst, :branches)), " branches)")
end

# Tables.jl: a table with column access, so DataFrame(gst) and other sinks work
Tables.istable(::Type{<:GSTFile}) = true
Tables.columnaccess(::Type{<:GSTFile}) = true

function Tables.columns(gst::GSTFile)
    columns = Tables.columns(getfield(gst, :tree))  # a NamedTuple, in UnROOT's order
    return columns[Tuple(getfield(gst, :branches))] # the same columns, in file order
end
