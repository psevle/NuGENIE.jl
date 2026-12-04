"""
    NuGENIE

Julia front end for the GENIE neutrino event generator.

Reads GENIE cross-section splines and event files, runs GENIE from typed
Julia configurations, and provides event-analysis helpers.
"""
module NuGENIE

# Source files are included here as they are written
include("pdg.jl")
include("targets.jl")

# The public API is exported here, e.g.:
export Nucleus, pdgcode, isnucleus
export TargetMix, targetstring, WATER

end # module NuGENIE
