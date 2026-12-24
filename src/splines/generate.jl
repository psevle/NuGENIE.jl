# Getting splines: from the cache if they're there, computed with gmkspl if not
#
# gmkspl uses one processor, and writes its file only when all its splines are done. So
# each probe and target gets a gmkspl of its own: they run side by side, and each result
# goes into the cache at once. After an interruption, only the missing ones are computed.
#
# Free nucleons come first. For resonances, gmkspl gets a nucleus' cross sections from
# those of free nucleons, and computes these itself if it isn't given them: for ν_μ on
# ¹⁶O up to 2 GeV that took 16 minutes, against 2 seconds when they were given.

"""
    getsplines(install::GENIEInstall, cfg::SplineConfig; jobs = 1,
               dir = NuGENIE.cachedir()) -> String

The path of the spline file for `cfg`, ready for a [`GenerationConfig`](@ref) or a
[`SplineSet`](@ref). Splines that aren't in the cache `dir` are computed first by
`install`'s `gmkspl`, which can take from seconds to days, and are stored there.

Each probe and target is computed and stored on its own, up to `jobs` at a time, then
all are merged into one file. So if it's interrupted, or one fails, calling it again
continues from there. `jobs` doesn't change the result: every `gmkspl` gets `cfg`'s seed.

Free protons and neutrons are computed first, because they make nuclei much faster,
unless `cfg` has `inputsplines` of its own.

Each `gmkspl` runs in a new folder in `dir`, named in a message, where you can follow
its log. The folder is deleted when it succeeds, and kept if it fails.

# Examples
```julia
genie = GENIEInstall(ContainerBackend("nugenie/genie:3.08.00"))
cfg = SplineConfig(probes = [:numu, :numubar], targets = WATER, tune = "G18_02a_00_000",
                   emax = 10, seed = 1, generatorlist = "CCQE")
path = getsplines(genie, cfg; jobs = 4)    # found at once the next time
xs = SplineSet(path)
```
"""
function getsplines(install::GENIEInstall, cfg::SplineConfig; jobs::Integer = 1,
                    dir::AbstractString = cachedir())
    jobs >= 1 || throw(ArgumentError("jobs must be at least 1, got $jobs"))
    found = findsplines(cfg, install.version; dir)
    found === nothing || return found
    checkconfig(install, cfg)

    if cfg.inputsplines === nothing && !all(_isnucleon, cfg.targets)
        free = _freenucleons(install, cfg, jobs, dir)
    else
        free = Dict{Int,Union{String,Nothing}}()
    end
    parts = [_part(cfg, probe, target; inputsplines = _isnucleon(target) ?
                   cfg.inputsplines : get(free, probe, cfg.inputsplines))
             for probe in cfg.probes for target in cfg.targets]
    path = _mergeparts(install, cfg, _runparts(install, parts, jobs, dir), dir)
    path === nothing &&
        throw(ArgumentError("the event generator list \"$(cfg.generatorlist)\" has no " *
                            "interactions for these probes and targets up to $(cfg.emax) GeV"))
    return path
end

const FREE_NUCLEONS = [1000000010, 1000010010]      # neutron, proton

_isnucleon(target) = Nucleus(target).A == 1

# `cfg` for one probe, and one or more targets
_part(cfg::SplineConfig, probes, targets; inputsplines = cfg.inputsplines) =
    SplineConfig(; probes, targets, inputsplines, cfg.tune, cfg.emax, cfg.seed, cfg.nknots,
                 cfg.generatorlist, cfg.output)

# For each probe, the path of its free-nucleon splines, or `nothing` if it has none
function _freenucleons(install, cfg, jobs, dir)
    parts = [_part(cfg, probe, nucleon) for probe in cfg.probes for nucleon in FREE_NUCLEONS]
    paths = _runparts(install, parts, jobs, dir)
    return Dict{Int,Union{String,Nothing}}(
        probe => _mergeparts(install, _part(cfg, probe, FREE_NUCLEONS),
                             [path for (part, path) in zip(parts, paths)
                              if only(part.probes) == probe], dir)
        for probe in cfg.probes)
end

# The paths of the parts' splines, computed up to `jobs` at a time; `nothing` for a part
# that has none. If some fail, the others are finished first
function _runparts(install, parts, jobs, dir)
    results = asyncmap(part -> _trypart(install, part, dir), parts; ntasks = jobs)
    failures = filter(r -> r isa Exception, results)
    if !isempty(failures)
        length(parts) > 1 && @warn "$(length(failures)) of $(length(parts)) gmkspl runs " *
                                    "failed. The others are in the cache: calling " *
                                    "getsplines again only computes what's missing"
        throw(first(failures))
    end
    return results
end

# Merges the parts' splines into `cfg`'s, and stores them; `nothing` if there are none
function _mergeparts(install, cfg, paths, dir)
    paths = filter(!isnothing, paths)
    isempty(paths) && return nothing
    found = findsplines(cfg, install.version; dir)      # as when `cfg` is the only part
    found === nothing || return found
    return mktempdir(dir) do tmp
        merged = mergesplines(paths, joinpath(tmp, "merged.xml"))
        storesplines(merged, cfg, install.version; dir)
    end
end

# _getpart, returning a failure instead of throwing it: the other parts go on
function _trypart(install, part, dir)
    try
        return _getpart(install, part, dir)
    catch err
        err isa InterruptException && rethrow()
        return err
    end
end

# The path of one part's splines, computed if they aren't in the cache, or `nothing` if
# there are none: ν_μ CCQE on a proton, say. gmkspl then writes an empty file.
function _getpart(install, part, dir)
    found = findsplines(part, install.version; dir)
    found === nothing || return found

    # cleanup = false: a failed run's folder must outlive this Julia session
    workdir = mktempdir(mkpath(dir); prefix = "running_", cleanup = false)
    @info "Computing splines with gmkspl: this can take a long time" probe =
        only(part.probes) target = only(part.targets) workdir
    output = run!(install.backend, part; workdir)
    path = isempty(readsplinexml(output).splines) ? nothing :
        storesplines(output, part, install.version; dir)
    rm(workdir; recursive = true)
    return path
end
