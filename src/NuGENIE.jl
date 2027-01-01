"""
    NuGENIE

Julia front end for the GENIE neutrino event generator.

Reads GENIE cross-section splines and event files, runs GENIE from typed
Julia configurations, and provides event-analysis helpers.
"""
module NuGENIE

import EzXML
import LorentzVectorHEP
import Tables
import UnROOT
import TOML

using Dates: now, UTC
using SHA: sha256
using Scratch: @get_scratch!

# Source files are included here as they are written
include("pdg.jl")
include("targets.jl")
include("units.jl")
include("tunes.jl")
include("flux.jl")
include("splines/keys.jl")
include("splines/xml.jl")
include("splines/interpolation.jl")
include("splines/splineset.jl")
include("io/trees.jl")
include("io/gst.jl")
include("io/rootracker.jl")
include("events/types.jl")
include("run/env.jl")
include("run/backends.jl")
include("run/locate.jl")
include("config.jl")
include("splines/cache.jl")
include("splines/merge.jl")
include("splines/generate.jl")
include("run/cli.jl")
include("run/execute.jl")
include("run/jobs.jl")
include("run/provenance.jl")

# The public API is exported here, e.g.:
export Nucleus, pdgcode, isnucleus
export TargetMix, targetstring, WATER
export to_1e38cm2, from_1e38cm2
export Tune, istuned
export Mono, FormulaFlux, HistFlux, FluxFile
export InteractionKey, interactionstring
export SplineFile, SplineRecord, readsplinexml
export XSecSpline, SplineSet, XSecSum, totalxsec
export GSTFile, RooTrackerFile
export GHepStatus, UndefinedStatus, InitialState, StableFinalState, IntermediateState,
       DecayedState, CorrelatedNucleon, NucleonTarget, DISPreFragmHadronicState,
       PreDecayResonantState, HadronInTheNucleus, FinalStateNuclearRemnant,
       NucleonClusterTarget
export Particle, Event, readevents
export GENIEEnvironment
export LocalBackend, ContainerBackend
export GENIEInstall, hastune
export GENIEError
export GenerationConfig, SplineConfig, ConvertConfig
export getsplines
export GenieRun, generate, outputfiles

end # module NuGENIE
