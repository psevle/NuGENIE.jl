# NuGENIE.jl

*A Julia front end for the GENIE neutrino event generator.*

!!! warning "Early development"
    NuGENIE.jl is not usable yet. See the
    [project plan](https://github.com/psevle/NuGENIE.jl/blob/main/PLAN.md) for the roadmap.

## What it will do

- Read GENIE cross-section splines and event files in pure Julia, with no GENIE install needed.
- Run GENIE (`gmkspl`, `gevgen`, `gntpc`) from typed, reproducible Julia configurations.
- Analyse events: kinematics, topologies, rates and plots.

## Installation

Not registered yet. For development:

```julia
pkg> dev https://github.com/psevle/NuGENIE.jl
```
