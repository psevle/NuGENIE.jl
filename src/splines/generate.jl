# Getting splines: from the cache if they're there, computed with gmkspl if not

"""
    getsplines(install::GENIEInstall, cfg::SplineConfig; dir = NuGENIE.cachedir()) -> String

The path of the spline file for `cfg`, ready for a [`GenerationConfig`](@ref) or a
[`SplineSet`](@ref). If the splines aren't in the cache `dir`, `install`'s `gmkspl`
computes them first, which can take from seconds to days, and they are stored there.

`gmkspl` runs in a new folder in `dir`, named in a message, where you can follow its
log. The folder is deleted when it succeeds, and kept if it fails.

# Examples
```julia
genie = GENIEInstall(ContainerBackend("nugenie/genie:3.08.00"))
cfg = SplineConfig(probes = :numu, targets = :O16, tune = "G18_02a_00_000",
                   emax = 10, seed = 1, generatorlist = "CCQE")
path = getsplines(genie, cfg)    # computed the first time, found at once after that
xs = SplineSet(path)
```
"""
function getsplines(install::GENIEInstall, cfg::SplineConfig;
                    dir::AbstractString = cachedir())
    found = findsplines(cfg, install.version; dir)
    found === nothing || return found

    checkconfig(install, cfg)
    # cleanup = false: a failed run's folder must outlive this Julia session
    workdir = mktempdir(mkpath(dir); prefix = "running_", cleanup = false)
    @info "Computing splines with gmkspl: this can take a long time" workdir
    output = run!(install.backend, cfg; workdir)
    path = storesplines(output, cfg, install.version; dir)
    rm(workdir; recursive = true)
    return path
end
