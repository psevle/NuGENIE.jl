# Configuration as commands
#
# A config becomes the command of its GENIE program, which runs in a work folder that
# writeinputs has prepared: input files are named as they are there.

"""
    Cmd(cfg::GenerationConfig) -> Cmd

The `gevgen` commands for `cfg`, to run in a work folder prepared by
[`NuGENIE.writeinputs`](@ref), for example with [`NuGENIE.run!`](@ref).
"""
function Base.Cmd(cfg::GenerationConfig)
    return `gevgen -n $(cfg.nevents) -p $(cfg.probe) -t $(targetstring(cfg.target))
            $(fluxargs(cfg.flux)) --tune $(cfg.tune) --cross-sections $(basename(cfg.splines))
            --event-generator-list $(cfg.generatorlist) --seed $(cfg.seed) -r $(cfg.runnumber)`
end

"""
    NuGENIE.writeinputs(cfg, workdir) -> String

Prepares the folder `workdir`, which must exist, to run `cfg`: copies its spline file
there, and puts its flux file there if it has one (see [`NuGENIE.writeflux`](@ref)).
Returns the folder's absolute path
"""
function writeinputs(cfg::GenerationConfig, workdir::AbstractString)
    _copyinto(cfg.splines, workdir)
    writeflux(cfg.flux, workdir)
    return abspath(workdir)
end

# Shown as the command, quited as for POSIX shell so that it can be pasted into on
function Base.show(io::IO, ::MIME"text/plain", cfg::GenerationConfig)
    println(io, "GenerationConfig for gevgen:")
    print(io, "  ", Base.shell_escape_posixly(Cmd(cfg)))
end
