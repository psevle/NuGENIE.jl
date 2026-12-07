# Spline keys: what a GENIE cross-section spline is *for*
#
# Each spline in a GENIE XML file is named "<algorithm>/<config>/<interaction>", e.g.
#   genie::LwlynSmithQELCCPXSec/Dipole/nu:14;tgt:1000080160;N:2112;proc:Weak[CC],QES;
# The interaction string is written by GENIE's Interaction::AsString() (GENIE 3.08):
#   nu:<probe>;tgt:<target>;[N:<hit nucleon>;][q:<hit quark>(s|v);]proc:<current>,<process>;[<exclusive tags>;]
# Exclusive tags (res:, charm:, hmult:(...), ...) are kept as one raw string: GENIE
# writes some of them without a ';' between them, so splitting them is unreliable.

# GENIE's names (InteractionType.h, ScatteringType.h) → the Symbols NuGENIE uses
const GENIE_CURRENTS = Dict(
    "Weak[CC]" => :CC,
    "Weak[NC]" => :NC,
    "EM" => :EM,
    "Weak[CC+NC+interference]" => :CCNC,
)
const GENIE_PROCESSES = Dict(
    "QES" => :QES, "DIS" => :DIS, "RES" => :RES, "COH" => :COH, "DFR" => :DFR,
    "MEC" => :MEC, "NuEEL" => :NuEEL, "IMD" => :IMD, "IMDAnh" => :IMDAnh,
    "CEvNS" => :CEvNS, "IBD" => :IBD, "GLR" => :GLR, "AMNuGamma" => :AMNuGamma,
    "1Kaon" => :SingleKaon, "1Pion" => :SinglePion,
    "PhotonCOH" => :PhotonCOH, "PhotonRES" => :PhotonRES, "Norm" => :Norm,
)
# The reverse lookups, to write keys back in GENIE's format.
const CURRENT_NAMES = Dict(v => k for (k, v) in GENIE_CURRENTS)
const PROCESS_NAMES = Dict(v => k for (k, v) in GENIE_PROCESSES)

"""
    InteractionKey(probe, target, hitnuc, hitquark, seaquark, current, process, exclusive)

The interaction a GENIE cross-section spline belongs to. Usually made with
`parse(InteractionKey, name)` from a spline name.

| Field | Type | Meaning |
|---|---|---|
| `probe` | `Int` | probe PDG code (`nu:`) |
| `target` | `Int` | target PDG code (`tgt:`) |
| `hitnuc` | `Int` | hit nucleon (`N:`), or 0 if none (e.g. coherent) |
| `hitquark` | `Int` | hit quark (`q:`), or 0 if none |
| `seaquark` | `Bool` | `true` for a sea quark `(s)`, `false` for valence `(v)` or none |
| `current` | `Symbol` | `:CC`, `:NC`, `:EM` or `:CCNC` |
| `process` | `Symbol` | `:QES`, `:RES`, `:DIS`, `:COH`, `:MEC`, … (GENIE's names) |
| `exclusive` | `String` | GENIE's exclusive tags, e.g. `"res:3"`, `"charm:incl"`, or `""` |

See also [`interactionstring`](@ref).
"""
struct InteractionKey
    probe::Int
    target::Int
    hitnuc::Int
    hitquark::Int
    seaquark::Bool
    current::Symbol
    process::Symbol
    exclusive::String

    function InteractionKey(probe::Integer, target::Integer, hitnuc::Integer,
                            hitquark::Integer, seaquark::Bool, current::Symbol,
                            process::Symbol, exclusive::AbstractString)
        haskey(CURRENT_NAMES, current) ||
            throw(ArgumentError("unknown current :$current; expected one of $(sort!(collect(keys(CURRENT_NAMES))))"))
        haskey(PROCESS_NAMES, process) ||
            throw(ArgumentError("unknown process :$process; expected one of $(sort!(collect(keys(PROCESS_NAMES))))"))
        return new(probe, target, hitnuc, hitquark, seaquark, current, process, exclusive)
    end
end

# Split a full spline name into (algorithm, interaction). The interaction string
# has no '/', so the last '/' before "nu:" separates the two.
function _split_spline_name(name::AbstractString)
    m = match(r"^(.+)/(nu:.+)$", name)
    m === nothing && throw(ArgumentError("not a GENIE neutrino spline name: \"$name\""))
    return (String(m[1]), String(m[2]))
end

const INTERACTION_REGEX = r"^nu:(-?\d+);tgt:(\d+);(?:N:(\d+);)?(?:q:(-?\d+)\((s|v)\);)?proc:([^,;]+),([^;]+);(.*)$"

"""
    parse(InteractionKey, s::AbstractString) -> InteractionKey

Read a GENIE interaction string such as
`"nu:14;tgt:1000080160;N:2112;proc:Weak[CC],QES;"`, or a full spline name that
ends with one (`"genie::LwlynSmithQELCCPXSec/Dipole/nu:14;…"`).

# Examples
```jldoctest
julia> parse(InteractionKey, "genie::LwlynSmithQELCCPXSec/Dipole/nu:14;tgt:1000080160;N:2112;proc:Weak[CC],QES;")
InteractionKey(14, 1000080160, 2112, 0, false, :CC, :QES, "")

julia> parse(InteractionKey, "nu:14;tgt:1000080160;N:2212;q:1(v);proc:Weak[CC],DIS;charm:incl;")
InteractionKey(14, 1000080160, 2212, 1, false, :CC, :DIS, "charm:incl")
```
"""
function Base.parse(::Type{InteractionKey}, s::AbstractString)
    interaction = occursin('/', s) ? _split_spline_name(s)[2] : s
    m = match(INTERACTION_REGEX, interaction)
    m === nothing && throw(ArgumentError("cannot read interaction string \"$interaction\""))

    probe  = parse(Int, m[1])
    target = parse(Int, m[2])
    hitnuc = m[3] === nothing ? 0 : parse(Int, m[3])
    hitquark = m[4] === nothing ? 0 : parse(Int, m[4])
    seaquark = m[5] == "s"
    current = get(GENIE_CURRENTS, m[6]) do
        throw(ArgumentError("unsupported interaction type \"$(m[6])\" in \"$interaction\""))
    end
    process = get(GENIE_PROCESSES, m[7]) do
        throw(ArgumentError("unknown scattering type \"$(m[7])\" in \"$interaction\""))
    end
    exclusive = rstrip(m[8], ';')
    return InteractionKey(probe,target, hitnuc, hitquark, seaquark, current, process, exclusive)
end

"""
    interactionstring(key::InteractionKey) -> String

The key written back in GENIE's interaction-string format: the inverse of
`parse(InteractionKey, s)`.

# Examples
```jldoctest
julia> key = parse(InteractionKey, "nu:14;tgt:1000080160;N:2112;proc:Weak[CC],RES;res:3;");

julia> interactionstring(key)
"nu:14;tgt:1000080160;N:2112;proc:Weak[CC],RES;res:3;"
```
"""
function interactionstring(key::InteractionKey)
    io = IOBuffer()
    print(io, "nu:", key.probe, ";tgt:", key.target, ";")
    key.hitnuc != 0 && print(io, "N:", key.hitnuc, ";")
    key.hitquark != 0 && print(io, "q:", key.hitquark, key.seaquark ? "(s)" : "(v)", ";")
    print(io, "proc:", CURRENT_NAMES[key.current], ",", PROCESS_NAMES[key.process], ";")
    isempty(key.exclusive) || print(io, key.exclusive, ";")
    return String(take!(io))
end
