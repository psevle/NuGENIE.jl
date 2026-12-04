"""
    NuGENIE

Julia front end for the GENIE neutrino event generator.

Reads GENIE cross-section splines and event files, runs GENIE from typed
Julia configurations, and provides event-analysis helpers.
"""
module NuGENIE

# Source files are included here as they are written
include("pdg.jl")

# The public API is exported here, e.g.:
export Nucleus, pdgcode, isnucleus

end # module NuGENIE
