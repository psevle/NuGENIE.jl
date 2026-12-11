# NuGENIE.jl

*A Julia front end for the GENIE neutrino event generator.*

!!! warning "Early development"
    NuGENIE.jl reads GENIE's files, but can't run GENIE yet. See the
    [project plan](https://github.com/psevle/NuGENIE.jl/blob/main/PLAN.md) for the roadmap.

## What it does

In pure Julia, with no GENIE installed:

- Read GENIE cross-section spline files and evaluate them exactly as GENIE does:
  [`SplineSet`](@ref), [`totalxsec`](@ref). See the
  [cross-section tutorial](tutorials/cross_sections.md).
- Read GENIE event files in the `gst` and `rootracker` formats, lazily and as tables:
  [`GSTFile`](@ref), [`RooTrackerFile`](@ref).
- Turn the events into Julia objects: [`Event`](@ref), [`Particle`](@ref),
  [`readevents`](@ref).

## What it will do

- Run GENIE (`gmkspl`, `gevgen`, `gntpc`) from typed, reproducible Julia configurations.
- Analyse events: kinematics, topologies, rates and plots.

## Installation

Not registered yet. For development:

```julia
pkg> dev https://github.com/psevle/NuGENIE.jl
```
