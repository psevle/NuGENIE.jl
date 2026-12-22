# Getting splines: from the cache if they're there, computed with gmkspl if not
#
# gmkspl uses one processor, and writes its file only when all its splines are done. So
# each probe and target gets a gmkspl of its own: they run side by side, and each result
# goes into the cache at once. After an interruption, only the missing ones are computed.

"""
    getsplines(install::GENIEInstall, cfg::SplineConfig; jobs = 1,
               dir = NuGENIE.cachedir()) -> String

The path of the spline file for `cfg`, ready for a [`GenerationConfig`](@ref) or a
[`SplineSet`](@ref). Splines that aren't in the cache `dir` are computed first by
`install`'s `gmkspl`, which can take from seconds to days, and are stored there.

Each probe and target is computed and stored on its own, up to `jobs` at a time, then
all are merged into one file. So if it's interrupted, or one fails, calling it again
continues from there. `jobs` doesn't change the result: every `gmkspl` gets `cfg`'s seed.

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

    parts = _parts(cfg)
    results = asyncmap(part -> _trypart(install, part, dir), parts; ntasks = jobs)
    failures = filter(r -> r isa Exception, results)
    if !isempty(failures)
        length(parts) > 1 && @warn "$(length(failures)) of $(length(parts)) gmkspl runs " *
                                   "failed. The others are in the cache: calling " *
                                   "getsplines again only computes what's missing"
        throw(first(failures))
    end
    paths = filter(!isnothing, results)
    isempty(paths) &&
        throw(ArgumentError("the event generator list \"$(cfg.generatorlist)\" has no " *
                            "interactions for these probes and targets up to $(cfg.emax) GeV"))
    length(parts) == 1 && return only(paths)      # stored already, under the same key

    return mktempdir(dir) do tmp
        merged = mergesplines(paths, joinpath(tmp, "merged.xml"))
        storesplines(merged, cfg, install.version; dir)
    end
end

# One config for each probe and target of `cfg`, otherwise the same
_parts(cfg::SplineConfig) =
    [SplineConfig(; probes, targets, cfg.tune, cfg.emax, cfg.seed, cfg.nknots,
                  cfg.generatorlist, cfg.inputsplines, cfg.output)
     for probes in cfg.probes for targets in cfg.targets]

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
