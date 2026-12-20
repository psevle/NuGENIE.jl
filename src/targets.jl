# Target mixtures, as passed to GENIE with `gevgen -t`
#
# GENIE reads the weights as *mass fractions*: each becomes a density-weighted
# path length (g/cm²), and the interaction probability is Na·(1/A)·σ·pL
# (GMCJDriver::InteractionProbability). GENIE itself checks nothing: it does
# not normalise the weights, and silently drops a repeated nucleus.

"""
    TargetMix(nucleus => weight, ...; normalize=false)
    TargetMix(nucleus)

A mixture of target nuclei with their **mass fractions**, as used by GENIE's
`gevgen -t`. Each `nucleus` can be a [`Nucleus`](@ref), a PDG code or a name in
[`PARTICLE_ALIASES`](@ref). A single nucleus gets weight 1.

The weights must be positive and sum to 1 (within 1e-6). With `normalize=true`
they are rescaled to sum to 1 instead. Each nucleus may appear only once.
Components are stored sorted by PDG code, so the order you give them in doesn't
matter. Iterating over a `TargetMix` gives `nucleus => weight` pairs.

See also [`targetstring`](@ref), [`WATER`](@ref).

# Examples
```jldoctest
julia> TargetMix(:O16 => 0.888, :H1 => 0.112)
TargetMix(1000010010 => 0.112, 1000080160 => 0.888)

julia> TargetMix(:C12 => 12, :H1 => 1; normalize = true)   # CH by mass
TargetMix(1000010010 => 0.07692307692307693, 1000060120 => 0.9230769230769231)

julia> TargetMix(:Ar40)
TargetMix(1000180400 => 1.0)
```
"""
struct TargetMix
    components::Vector{Pair{Nucleus,Float64}}

    function TargetMix(components::Vector{Pair{Nucleus,Float64}}; normalize::Bool=false)
        isempty(components) && throw(ArgumentError("a target mix needs at least one nucleus"))
        for (nucleus, weight) in components
            isfinite(weight) && weight > 0 || throw(ArgumentError(
                "weights must be positive and finite, got $weight for $(pdgcode(nucleus))"))
        end
        allunique(first.(components)) ||
            throw(ArgumentError("each nucleus may appear only once in a target mix"))

        total = sum(last, components)
        if normalize
            components = [nucleus => weight / total for (nucleus, weight) in components]
        elseif !isapprox(total, 1; atol=1e-6)
            throw(ArgumentError("weights must sum to 1, got $total; " *
                                "use `normalize=true` to rescale them"))
        end
        return new(sort(components; by = c -> pdgcode(first(c))))
    end
end

TargetMix(pairs::Pair...; normalize::Bool=false) =
    TargetMix(Pair{Nucleus,Float64}[Nucleus(first(p)) => last(p) for p in pairs]; normalize)

TargetMix(target::Union{Nucleus,Symbol,Integer}) = TargetMix(target => 1.0)

# Already a mix: returned as it is, so TargetMix(target) works for any target
TargetMix(mix::TargetMix) = mix

# Iteration: `for (nucleus, weight) in mix`, `collect(mix)`, `length(mix)`.
Base.iterate(mix::TargetMix, state...) = iterate(mix.components, state...)
Base.length(mix::TargetMix) = length(mix.components)
Base.eltype(::Type{TargetMix}) = Pair{Nucleus,Float64}

# A struct holding a Vector is only `==` to itself by default, so define
# equality by content. Whatever is `==` must also have the same hash.
Base.:(==)(a::TargetMix, b::TargetMix) = a.components == b.components
Base.hash(mix::TargetMix, h::UInt) = hash(mix.components, hash(:TargetMix, h))

# Printed form is valid Julia that rebuilds the mix.
function Base.show(io::IO, mix::TargetMix)
    print(io, "TargetMix(")
    join(io, ("$(pdgcode(n)) => $w" for (n, w) in mix), ", ")
    print(io, ")")
end

"""
    targetstring(mix::TargetMix) -> String

The mix in GENIE's `-t` format: `code1[weight1],code2[weight2],...`,
or just the code for a single nucleus.

# Examples
```jldoctest
julia> targetstring(TargetMix(:O16 => 0.888, :H1 => 0.112))
"1000010010[0.112],1000080160[0.888]"

julia> targetstring(TargetMix(:Ar40))
"1000180400"
```
"""
function targetstring(mix::TargetMix)
    length(mix) == 1 && return string(pdgcode(first(only(mix.components))))
    return join(("$(pdgcode(n))[$w]" for (n, w) in mix), ",")
end

"""
    parse(TargetMix, s::AbstractString) -> TargetMix

Read a GENIE `-t` string such as `"1000080160[0.888],1000010010[0.112]"` or
`"1000180400"`. Unlike GENIE, malformed entries raise an `ArgumentError`.
"""
function Base.parse(::Type{TargetMix}, s::AbstractString)
    entries = split(s, ',')
    if length(entries) == 1 && !occursin('[', s)
        return TargetMix(parse(Int, strip(s)))
    end
    pairs = map(entries) do entry
        m = match(r"^\s*(\d+)\[([^\]]+)\]\s*$", entry)
        m === nothing &&
            throw(ArgumentError("cannot read target entry \"$entry\"; expected code[weight]"))
        parse(Int, m[1]) => parse(Float64, m[2])
    end
    return TargetMix(pairs...)
end

"""
    WATER

H₂O as a [`TargetMix`](@ref) of ¹⁶O and ¹H by mass, from the standard atomic
weights O = 15.999 and H = 1.008: mass fractions 0.8881 and 0.1119.
"""
const WATER = TargetMix(:O16 => 15.999, :H1 => 2 * 1.008; normalize = true)
