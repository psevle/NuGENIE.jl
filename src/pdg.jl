# PDG particle codes, with GENIE's code scheme for nuclei
#
# Nuclei use the 10-digit PDG extension 10LZZZAAAI:
#   L   = number of strange quarks (hypernuclei)
#   ZZZ = charge Z, AAA = mass number A
#   I   = isomer level (0 = ground state)
# e.g. O16 = 1000080160, Ar40 = 1000180400.
# GENIE pseudo-particles (such as the nucleon pairs used for MEC, 2000000200)
# are >= 2000000000 and are *not* nuclei.

"""
    Nucleus(Z, A, L=0, I=0)
    Nucleus(code::Integer)
    Nucleus(name::Symbol)

A nucleus with charge `Z`, mass number `A`, `L` strange quarks and isomer level `I`.

Build one from its fields, from a 10-digit PDG code `10LZZZAAAI`, or from a name
in [`PARTICLE_ALIASES`](@ref). Throws an `ArgumentError` for impossible input.
A free proton target is `Nucleus(1, 1)` and a free neutron target `Nucleus(0, 1)`.

# Examples
```jldoctest
julia> Nucleus(8, 16)
Nucleus(8, 16, 0, 0)

julia> Nucleus(1000180400)
Nucleus(18, 40, 0, 0)

julia> Nucleus(:C12) == Nucleus(6, 12)
true
```
"""
struct Nucleus
    Z::Int
    A::Int
    L::Int
    I::Int

    # Inner constructor: the only way to create a Nucleus, so every Nucleus is valid.
    function Nucleus(Z::Integer, A::Integer, L::Integer=0, I::Integer=0)
        1 <= A <= 999   || throw(ArgumentError("mass number A must be in 1:999, got A = $A"))
        0 <= Z <= A     || throw(ArgumentError("charge Z must be in 0:A (A = $A), got Z = $Z"))
        0 <= L <= 9     || throw(ArgumentError("strange-quark count L must be in 0:9, got L = $L"))
        0 <= I <= 9     || throw(ArgumentError("isomer level I must be in 0:9, got I = $I"))
        return new(Z, A, L, I)
    end
end

# Split a code into its 10LZZZAAAI digit groups, without any checks.
# `prefix` is everything left of L, which is 10 for a nucleus.
function _nuclear_fields(code::Integer)
    rest, I     = divrem(code, 10)
    rest, A     = divrem(rest, 1000)
    rest, Z     = divrem(rest, 1000)
    prefix, L   = divrem(rest, 10)
    return (; prefix, Z, A, L, I)
end

"""
    isnucleus(code::Integer) -> Bool

Return `true` if `code` is valid nuclear PDG code `10LZZZAAAI`
(with `A ≥ 1` and `Z ≤ A`), `false` otherwise.

# Examples
```jldoctest
julia> isnucleus(1000080160)
true

julia> isnucleus(2212)          # a proton as a particle, not as a target
false

julia> isnucleus(2000000200)    # GENIE pseudo-particle (MEC nucleon pair)
false
```
"""
function isnucleus(code::Integer)
    code > 0 || return false
    f = _nuclear_fields(code)
    return f.prefix == 10 && f.A >= 1 && f.Z <= f.A
end

function Nucleus(code::Integer)
    isnucleus(code) ||
        throw(ArgumentError("$code is not a nuclear PDG code of the form 10LZZZAAAI"))
    f = _nuclear_fields(code)
    return Nucleus(f.Z, f.A, f.L, f.I)
end

"""
    PARTICLE_ALIASES

Short names for common probes and targets, mapped to their PDG codes.
Used by [`pdgcode`](@ref) and [`Nucleus`](@ref) when given a `Symbol`.
"""
const PARTICLE_ALIASES = Dict{Symbol,Int}(
    :nue        => 12,
    :nuebar     => -12,
    :numu       => 14,
    :numubar    => -14,
    :nutau      => 16,
    :nutaubar   => -16,
    :H1         => 1000010010,
    :C12        => 1000060120,
    :O16        => 1000080160,
    :Ar40       => 1000180400,
)

"""
    pdgcode(n::Nucleus) -> Int
    pdgcode(name::Symbol) -> Int
    pdgcode(code::Integer) -> Int

The PDG code of a nucleus, of a named particle in [`PARTICLE_ALIASES`](@ref),
or any integer code passed through unchanged. Functions can then accept
any of the three forms by calling `pdgcode` on their argument.

# Examples
```jldoctest
julia> pdgcode(Nucleus(18, 40))
1000180400

julia> pdgcode(:numubar)
-14
```
"""
pdgcode(n::Nucleus) = 1_000_000_000 + 10_000_000 * n.L + 10_000 * n.Z + 10 * n.A + n.I

function pdgcode(name::Symbol)
    return get(PARTICLE_ALIASES, name) do
        known = join(sort!(collect(keys(PARTICLE_ALIASES))), ", ")
        throw(ArgumentError("unknown particle name :$name; known names: $known"))
    end
end

pdgcode(code::Integer) = Int(code)

Nucleus(name::Symbol) = Nucleus(pdgcode(name))

Nucleus(n::Nucleus) = n
