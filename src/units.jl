# Units. NuGENIE follows GENIE: numbers are plain Float64 in natural units
# (ħ = c = 1, energies in GeV). Cross sections in the spline ZML files are in
# GeV⁻²; at the user-facing edges NuGENIE shows them in 10⁻³⁸ cm².

"""
    NuGENIE.Units

Unit constants in GENIE's natural system (ħ = c = 1, energies in GeV), defined
exactly as in GENIE's `Framework/Convertions/Units.h`. Multiply by a unit to go
*to* natural units, divide by it to go *from* natural units:

```julia
σ_cm2 = σ / Units.cm2        # GeV⁻² → cm²
r     = 2.5 * Units.fm       # 2.5 fm → GeV⁻¹
```

| Name | Meaning | Value in natural units |
|---|---|---|
| `GeV`, `MeV` | energy | 1, 10⁻³ |
| `hbarc` | ħc in GeV·m (CODATA 2018) | 1.973269804 × 10⁻¹⁶ |
| `m`, `cm`, `fm` | length | 1/ħc, … (GeV⁻¹) |
| `m2`, `cm2`, `barn`, `mb` | area | 1 cm² ≈ 2.568 × 10²⁷ GeV⁻² |

Nothing is exported: write `NuGENIE.Units.cm2`, or `using NuGENIE.Units: cm2`.
"""
module Units

const GeV = 1.0
const MeV = 1e-3 * GeV

# ħc in GeV·m. It fixes every length unit, as in GENIE.
const hbarc = 1.973269804e-16

const meter         = 1 / (hbarc * GeV)    # 1 m in GeV⁻¹
const centimeter    = 0.01 * meter
const fermi         = 1e-15 * meter

const meter2        = meter * meter
const centimeter2   = centimeter * centimeter
const barn          = 1e-28 * meter2
const millibarn     = 1e-3 * barn

# Short names, as in GENIE
const m   = meter
const cm  = centimeter
const fm  = fermi
const m2  = meter2
const cm2 = centimeter2
const mb  = millibarn

end # module Units

# The factor GeV⁻² → 10⁻³⁸ cm², written as in GENIE's gspl2root.
const GEV2_TO_1E38CM2 = 1e38 / Units.cm2

"""
    to_1e38cm2(σ) -> Float64

Convert a cross section from GENIE's natural units (GeV⁻², as stored in spline
XML files) to 10⁻³⁸ cm², the unit NuGENIE shows cross sections in. Uses the same
factor as GENIE's `gspl2root`.

# Examples
```jldoctest
julia> to_1e38cm2(1.7367799557e-10)   # νμ CCQE on ¹⁶O neutrons at 1.05 GeV, per nucleus
6.762662883446605
```
"""
to_1e38cm2(σ::Real) = σ * GEV2_TO_1E38CM2

"""
    from_1e38cm2(σ) -> Float64

Convert a cross section from 10⁻³⁸ cm² to GENIE's natural units (GeV⁻²).
The inverse of [`to_1e38cm2`](@ref).
"""
from_1e38cm2(σ::Real) = σ / GEV2_TO_1E38CM2
