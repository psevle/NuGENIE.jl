# Neutrino fluxes for gevgen: the energies its events are drawn from
#
# gevgen takes a flux as -e (one energy, or a range emin,emax) and -f (the shape over
# the range). With one energy -f is ignored, so every flux but Mono gives a range.
# Without a ROOT histogram, GENIE draws 100 000 energies form the shape into a 
# 300-bin histogram between emin and emax, and draws its events' energies from that;
# it saves that histogram as `spectrum` in input-flux.root, in the work folder

"""
    AbstractFlux

A neutrino flux for `gevgen`, with energies in GeV: [`Mono`](@ref),
[`FormulaFlux`](@ref), [`HistFlux`](@ref) or [`FluxFile`](@ref).
"""
abstract type AbstractFlux end

"""
    Mono(energy)

All neutrinos at one `energy`, in GeV.
"""
struct Mono <: AbstractFlux
    energy::Float64
    function Mono(energy::Real)
        (isfinite(energy) && energy > 0) ||
            throw(ArgumentError("a neutrino energy must be above zero (GeV), got $energy"))
        return new(energy)
    end
end

"""
    FormulaFlux(formula, emin, emax)

A flux shaped like `formula`, a ROOT formula in the energy `x` (GeV), between `emin`
and `emax`: for example `FormulaFlux("x*ecp(-x)", 0.5, 10)`.
"""
struct FormulaFlux <: AbstractFlux
    formula::String
    emin::Float64
    emax::Float64
    function FormulaFlux(formula::AbstractString, emin::Real, emax::Real)
        isempty(strip(formula)) && throw(ArgumentError("a FormulaFlux needs a formula"))
        _checkrange(emin, emax)
        return new(formula, emin, emax)
    end
end

"""
    HistFlux(edges, values)

A flux givven a histogram: `values[i]` is the flux per unit energy (for example
ν/cm²/GeV) between `edges[i]` and `[edges[i+1]`, in GeV.

`gevgen` gets it as a text file of points (energy, flux): each bin's centre, and the
outer edge with the end bins' values. GENIE draws a smooth curve (a cubic spline)
through the points, so sharp step are rounded off; it then fills its 300-bin
histogram from that curve.
"""
struct HistFlux <: AbstractFlux
    edges::Vector{Float64}
    values::Vector{Float64}
    function HistFlux(edges::AbstractVector{<:Real}, values::AbstractVector{<:Real})
        if isempty(values) || length(edges) != length(values) + 1
            throw(ArgumentError("a HistFlux needs at least one bin, and one more edge " *
                                "than values: got $(length(edges)) edges and " *
                                "$(length(values)) values"))
        end
        _checkrange(first(edges), last(edges))
        all(diff(edges) .> 0) || throw(ArgumentError("a HistFlux's edges must increase"))
        all(v -> isfinite(v) && v >= 0, values) ||
            throw(ArgumentError("A HistFlux's values must be finite and not negative"))
        any(>(0), values) || throw(ArgumentError("a HistFlux's values are all zero"))
        # Copies: changing the caller's arrays later can't change (or break) this flux
        return new(Vector{Float64}(edges), Vector{Float64}(values))
    end
end

"""
    FluxFile(path, emin, emax; histogram = nothing)

A flux from a file, used between `emin` and `emax` (GeV):

- a text file with two columns, energy (GeV) and flux, like those in
  `\$GENIE/data/flux`. GENIE draws a smooth curve through the points, as for
  [`HistFlux`](@ref).
- a ROOT file (`.root`) with the 1-D histogram `histogram`, used bin by bin. GENIE
  multiplies its contents by the bin widths if they vary, so they should be per unit
  energy.

The file is copied into the work folder, where GENIE can read it.
"""
struct FluxFile <: AbstractFlux
    path::String
    emin::Float64
    emax::Float64
    histogram::Union{String,Nothing}
    function FluxFile(path::AbstractString, emin::Real, emax::Real;
                      histogram::Union{AbstractString,Nothing} = nothing)
        isfile(path) || throw(ArgumentError("flux file \"$path\" not found"))
        isroot = endswith(path, ".root")
        if isroot && histogram === nothing
            throw(ArgumentError("which histogram in \"$path\" is the flux? " *
                                "Give it as FluxFile(path, emin, emax; histogram = name)"))
        elseif !isroot && histogram !== nothing
            throw(ArgumentError("a histogram can only come from a ROOT file (.root), " *
                                "not \"$path\""))
        end
        _checkrange(emin, emax)
        return new(abspath(path), emin, emax, histogram)
    end
end

# The file a HistFlux is written to, in the work folder
const HISTFLUX_FILE = "flux.txt"

"""
    NuGENIE.energyrange(flux) -> (emin, emax)

The energies `flux` covers, in GeV. For [`Mono`](@ref), `emin == emax`
"""
function energyrange end

energyrange(flux::Mono) = (flux.energy, flux.energy)
energyrange(flux::Union{FormulaFlux,FluxFile}) = (flux.emin, flux.emax)
energyrange(flux::HistFlux) = (first(flux.edges), last(flux.edges))

"""
    NuGENIE.fluxargs(flux) -> Vector{Strong}

The words `gevgen` needs for `flux`: `-e` iwth its energy or range and, for all but
[`Mono`](@ref), `-f` with its shape.

# Examples
```jldoctest
julia> NuGENIE.fluxargs(Mono(1))
2-element Vector{String}:
 "-e"
 "1.0"

julia> NuGENIE.fluxargs(FormulaFlux("x*exp(-x)", 0.5, 10))
4-element Vector{String}:
 "-e"
 "0.5,10.0"
 "-f"
 "x*exp(-x)"
```
"""
function fluxargs end

fluxargs(flux::Mono) = ["-e", string(flux.energy)]
fluxargs(flux::FormulaFlux) = ["-e", _rangearg(flux), "-f", flux.formula]
fluxargs(flux::HistFlux) = ["-e", _rangearg(flux), "-f", HISTFLUX_FILE]

function fluxargs(flux::FluxFile)
    name = basename(flux.path)
    shape = flux.histogram === nothing ? name : "$name,$(flux.histogram)"
    return ["-e", _rangearg(flux), "-f", shape]
end

"""
    NuGENIE.writeflux(flux, workdir) -> Union{String,Nothing}

Puts the file `flux` needs into the folder `workdir`, which must exist, and returns
its path: [`HistFlux`](@ref) writes its points, [`FluxFile`](@ref) copies its file.
The other need no file and return `nothing`.
"""
function writeflux end

writeflux(::AbstractFlux, workdir::AbstractString) = nothing

function writeflux(flux::HistFlux, workdir::AbstractString)
    path = joinpath(_checkdir(workdir), HISTFLUX_FILE)
    energies, values = _points(flux)
    open(path, "w") do io
        for (energy, value) in zip(energies, values)
            println(io, energy, ' ', value)
        end
    end
    return path
end

writeflux(flux::FluxFile, workdir::AbstractString) = _copyinto(flux.path, workdir)

# Copies the file at `path` into the folder `dir`, which must exist, and returns the
# copy's path. cp refuses to copy a file onto itself, so a file already there stays.
function _copyinto(path, dir)
    dest = joinpath(_checkdir(dir), basename(path))
    samefile(path, dest) || cp(path, dest; force = true)
    return dest
end

# The points gevgen gets for a HistFlux: each bin's centre, and the outer edges with
# the end bins' values, so that GENIE's curve covers the whole range
function _points(flux::HistFlux)
    edges, values = flux.edges, flux.values
    centres = (edges[1:end-1] .+ edges[2:end]) ./ 2
    return [first(edges); centres; last(edges)], [first(values); values; last(values)]
end

# gevgen's energy range: emin, emax
_rangearg(flux::AbstractFlux) = join(energyrange(flux), ',')

# An energy range in GeV, as gevgen accepts it: 0 ≤ emin < emax
function _checkrange(emin, emax)
    if !(isfinite(emin) && isfinite(emax) && 0 <= emin < emax)
        throw(ArgumentError("an energy range must have 0 ≤ emin < emax (GeV), " *
                            "got $emin to $emax"))
    end
end
