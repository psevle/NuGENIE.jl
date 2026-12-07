# A set of cross-section splines, looked up by interaction, and totals built from them

"""
    SplineSet(file::SplineFile)
    SplineSet(path)

All splines of a GENIE spline file, ready to evaluate, looked up by
[`InteractionKey`](@ref) (or by GENIE's interaction string). Each spline is an
[`XSecSpline`](@ref) and gives cross sections in GeV⁻² per nucleus.

```julia
set = SplineSet("xsec.xml")
σ = set["nu:14;tgt:1000080160;N:2112;proc:Weak[CC],QES;"]
to_1e38cm2(σ(1.0))      # in 10⁻³⁸ cm²
```
"""
struct SplineSet
    tune::String
    splines::Dict{InteractionKey,XSecSpline}
end

function SplineSet(file::SplineFile)
    splines = Dict{InteractionKey,XSecSpline}()
    for r in file.splines
        haskey(splines, r.key) && throw(ArgumentError(
            "two splines for $(interactionstring(r.key)) in $(file.path)"))
        splines[r.key] = XSecSpline(r.energies, r.xsecs)
    end
    return SplineSet(file.tune, splines)
end

SplineSet(path::AbstractString) = SplineSet(readsplinexml(path))

Base.getindex(set::SplineSet, key::InteractionKey) = set.splines[key]
Base.getindex(set::SplineSet, name::AbstractString) = set[parse(InteractionKey, name)]
Base.haskey(set::SplineSet, key::InteractionKey) = haskey(set.splines, key)
Base.keys(set::SplineSet) = keys(set.splines)
Base.length(set::SplineSet) = length(set.splines)

function Base.show(io::IO, set::SplineSet)
    print(io, "SplineSet(tune = ", set.tune, ", ", length(set), " splines)")
end

"""
    XSecSum

A weighted sum of [`XSecSpline`](@ref)s, as returned by [`totalxsec`](@ref).
Call it with an energy in GeV, like a single spline.
"""
struct XSecSum
    weights::Vector{Float64}
    splines::Vector{XSecSpline}
end

function (σ::XSecSum)(E::Real)
    total = 0.0
    for (w, spl) in zip(σ.weights, σ.splines)
        total += w * spl(E)
    end
    return total
end

Base.show(io::IO, σ::XSecSum) = print(io, "XSecSum(", length(σ.splines), " splines)")

"""
    totalxsec(set, probe, target; current = nothing, process = nothing) -> XSecSum

The total cross section of `probe` on `target`: the sum of every spline in `set`
for that probe and target, over hit nucleons, hit quarks, resonances and processes.
Give `current` (`:CC`, `:NC`, ...) or `process` (`:QES`, `:RES`, `:DIS`, ...) to sum
only part of them. The result is a function of energy (GeV), in GeV⁻²:

| `target` | Result |
|---|---|
| one nucleus: a `Nucleus`, name or PDG code | σ per nucleus, as `tot_cc` etc. in GENIE's `gspl2root` |
| a [`TargetMix`](@ref) (mass fractions wᵢ) | σ per nucleon: Σᵢ wᵢ σᵢ / Aᵢ, the weighting GENIE uses for a mix |

Throws an `ArgumentError` if `set` has no matching spline for a target nucleus.

# Examples
```jldoctest
julia> set = SplineSet(pkgdir(NuGENIE, "test", "fixtures", "xsec_O16_numu_CC.xml"))
SplineSet(tune = G18_02a_00_000, 46 splines)

julia> σ = totalxsec(set, :numu, :O16; current = :CC)
XSecSum(46 splines)

julia> round(to_1e38cm2(σ(1.0)), digits = 2)    # 10⁻³⁸ cm² per ¹⁶O nucleus at 1 GeV
15.82
```
"""
function totalxsec(set::SplineSet, probe, target::Union{Nucleus,Symbol,Integer};
                   current = nothing, process = nothing)
    p, t = pdgcode(probe), pdgcode(target)
    splines = [spl for (key, spl) in set.splines
               if key.probe == p && key.target == t &&
                  (current === nothing || key.current == current) &&
                  (process === nothing || key.process == process)]
    isempty(splines) && throw(ArgumentError(
        "no splines for probe $p on target $t (current = $current, process = $process)"))
    return XSecSum(ones(length(splines)), splines)
end

function totalxsec(set::SplineSet, probe, mix::TargetMix; kwargs...)
    weights, splines = Float64[], XSecSpline[]
    for (nucleus, w) in mix
        σ = totalxsec(set, probe, nucleus; kwargs...)
        append!(weights, (w / nucleus.A) .* σ.weights)
        append!(splines, σ.splines)
    end
    return XSecSum(weights, splines)
end

