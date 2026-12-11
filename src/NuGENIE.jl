"""
    NuGENIE

Julia front end for the GENIE neutrino event generator.

Reads GENIE cross-section splines and event files, runs GENIE from typed
Julia configurations, and provides event-analysis helpers.
"""
module NuGENIE

import EzXML
import Tables
import UnROOT

# Source files are included here as they are written
include("pdg.jl")
include("targets.jl")
include("units.jl")
include("splines/keys.jl")
include("splines/xml.jl")
include("splines/interpolation.jl")
include("splines/splineset.jl")
include("io/trees.jl")
include("io/gst.jl")
include("io/rootracker.jl")

# The public API is exported here, e.g.:
export Nucleus, pdgcode, isnucleus
export TargetMix, targetstring, WATER
export to_1e38cm2, from_1e38cm2
export InteractionKey, interactionstring
export SplineFile, SplineRecord, readsplinexml
export XSecSpline, SplineSet, XSecSum, totalxsec
export GSTFile, RooTrackerFile

end # module NuGENIE
