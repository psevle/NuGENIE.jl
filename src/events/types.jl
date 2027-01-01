# GENIE events as Julia objects: an Event holds the interaction and its particles,
# in the order of GENIE's event record (GHEP), read from a rootracker file.

"""
    GHepStatus

The status of a [`Particle`](@ref) in a GENIE event: GENIE's `GHepStatus_t`, with
the same names, without the `kISt` prefix (`UndefinedStatus` for `kIStUndefined`).

| Value | Name | Meaning |
|---|---|---|
| -1 | `UndefinedStatus` | undefined |
| 0 | `InitialState` | initial state: the probe and the target |
| 1 | `StableFinalState` | stable final state: the particles a detector simulation tracks |
| 2 | `IntermediateState` | intermediate |
| 3 | `DecayedState` | decayed |
| 10 | `CorrelatedNucleon` | correlated nucleon |
| 11 | `NucleonTarget` | hit nucleon |
| 12 | `DISPreFragmHadronicState` | DIS hadronic system before hadronization |
| 13 | `PreDecayResonantState` | resonance, before its decay |
| 14 | `HadronInTheNucleus` | hadron inside the nucleus, before FSI |
| 15 | `FinalStateNuclearRemnant` | final-state nuclear remnant |
| 16 | `NucleonClusterTarget` | hit nucleon pair (MEC) |

`GHepStatus(1)` gives `StableFinalState`, and `Int(StableFinalState)` gives 1.
"""
@enum GHepStatus::Int32 begin
    UndefinedStatus = -1
    InitialState = 0
    StableFinalState = 1
    IntermediateState = 2
    DecayedState = 3
    CorrelatedNucleon = 10
    NucleonTarget = 11
    DISPreFragmHadronicState = 12
    PreDecayResonantState = 13
    HadronInTheNucleus = 14
    FinalStateNuclearRemnant = 15
    NucleonClusterTarget = 16
end

"""
    Particle

One particle of an [`Event`](@ref).

| Field | Type | Meaning |
|---|---|---|
| `pdg` | `Int` | PDG code (GENIE's pseudo-particles start at 2000000000) |
| `status` | [`GHepStatus`](@ref) | e.g. `InitialState`, `StableFinalState` |
| `p4` | `LorentzVector{Float64}` | four-momentum in the lab frame, in GeV |
| `mothers` | `UnitRange{Int}` | positions of its mothers in the event's `particles` (empty if none) |
| `daughters` | `UnitRange{Int}` | positions of its daughters (empty if none) |

`p4` is a `LorentzVector` from LorentzVectorHEP.jl, with fields `t, x, y, z`
(E, px, py, pz); `using LorentzVectorHEP` gives `energy`, `mass`, `pt` and more.
"""
struct Particle
    pdg::Int
    status::GHepStatus
    p4::LorentzVectorHEP.LorentzVector{Float64}
    mothers::UnitRange{Int}
    daughters::UnitRange{Int}
end

function Base.show(io::IO, p::Particle)
    print(io, "Particle(", p.pdg, ", ", p.status, ", E = ", round(p.p4.t; digits = 3), " GeV)")
end

"""
    Event

One GENIE event: the interaction and all its particles, from the initial to the
final state, in the order of GENIE's event record. Made by [`readevents`](@ref),
or by `Event(rt, i)` for event `i` (counted from 1) of a [`RooTrackerFile`](@ref).

| Field | Type | Meaning |
|---|---|---|
| `number` | `Int` | GENIE's event number (counted from 0) |
| `interaction` | [`InteractionKey`](@ref) | probe, target, hit nucleon, current, process, … |
| `xsec` | `Float64` | cross section of the interaction at the probe energy, per nucleus, in GeV⁻² |
| `weight` | `Float64` | event weight (1 for unweighted events) |
| `vertex` | `NTuple{4,Float64}` | interaction vertex (x, y, z, t) in detector coordinates, in SI units (m, s) |
| `particles` | `Vector{`[`Particle`](@ref)`}` | the particles: the probe first, then the target |

# Examples
```jldoctest
julia> rt = RooTrackerFile(pkgdir(NuGENIE, "test", "fixtures", "numu_O16_CC.gtrac.root"));

julia> ev = Event(rt, 1)
Event(0, nu:14;tgt:1000080160;N:2112;q:1(v);proc:Weak[CC],DIS;, 11 particles)

julia> ev.interaction.process
:DIS

julia> μ = ev.particles[5]
Particle(13, StableFinalState, E = 0.74 GeV)

julia> ev.particles[μ.mothers]          # where the muon came from
1-element Vector{Particle}:
 Particle(14, InitialState, E = 4.934 GeV)
```
"""
struct Event
    number::Int
    interaction::InteractionKey
    xsec::Float64
    weight::Float64
    vertex::NTuple{4,Float64}
    particles::Vector{Particle}
end

function Base.show(io::IO, ev::Event)
    print(io, "Event(", ev.number, ", ", interactionstring(ev.interaction), ", ",
          length(ev.particles), " particles)")
end

# GENIE gives a run of particles by its first and last position, counted from 0,
# with -1 for none (and last = -1 when there is just one). Julia counts from 1.
function _positions(from::Integer, to::Integer)
    from < 0 && return 1:0                       # an empty range
    return (Int(from) + 1):(Int(max(from, to)) + 1)
end

function Event(rt::RooTrackerFile, i::Integer)
    row = rt[i]
    pdg, status, p4 = row.StdHepPdg, row.StdHepStatus, row.StdHepP4
    fm, lm, fd, ld = row.StdHepFm, row.StdHepLm, row.StdHepFd, row.StdHepLd
    particles = [Particle(pdg[k], GHepStatus(status[k]),
                          # GENIE stores (px, py, pz, E); a LorentzVector is (E, px, py, pz)
                          LorentzVectorHEP.LorentzVector(p4[k][4], p4[k][1], p4[k][2], p4[k][3]),
                          _positions(fm[k], lm[k]), _positions(fd[k], ld[k]))
                 for k in 1:row.StdHepN]
    return Event(row.EvtNum, parse(InteractionKey, row.EvtCode),
                 from_1e38cm2(row.EvtXSec), row.EvtWght, Tuple(row.EvtVtx), particles)
end

"""
    readevents(rt::RooTrackerFile)
    readevents(path)
    readevents(run::GenieRun)

The events of a rootracker file, as [`Event`](@ref)s. Lazy: an event is read when
a loop reaches it, and `collect(readevents(rt))` reads them all.

A [`GenieRun`](@ref) gives the events of all its jobs, one job after the other. It must
have been made with" `:rootracker` among its `formats`.
"""
readevents(rt::RooTrackerFile) = (Event(rt, i) for i in 1:length(rt))
readevents(path::AbstractString) = readevents(RooTrackerFile(path))
