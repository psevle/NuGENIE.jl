# Configurations as commands
#
# A config becomes the command of its GENIE program, which runs in a work folder that
# writeinputs has prepared: input files are named as they are there.

"""
    Cmd(cfg::NuGENIE.AbstractConfig) -> Cmd

The command for `cfg`: `gevgen` for a [`GenerationConfig`](@ref), `gmkspl` for a
[`SplineConfig`](@ref) and `gntpc` for a [`ConvertConfig`](@ref). It runs in a work
folder prepared by [`NuGENIE.writeinputs`](@ref); [`NuGENIE.run!`](@ref) does both.
"""
function Base.Cmd(cfg::GenerationConfig)
    return `gevgen -n $(cfg.nevents) -p $(cfg.probe) -t $(targetstring(cfg.target))
            $(fluxargs(cfg.flux)) --tune $(cfg.tune) --cross-sections $(basename(cfg.splines))
            --event-generator-list $(cfg.generatorlist) --seed $(cfg.seed) -r $(cfg.runnumber)`
end

function Base.Cmd(cfg::SplineConfig)
    # Optional options: an empty vector interpolated into a Cmd disappears
    knots = cfg.nknots === nothing ? String[] : ["-n", string(cfg.nknots)]
    input = cfg.inputsplines === nothing ? String[] :
            ["--input-cross-sections", basename(cfg.inputsplines), "--no-copy"]
    return `gmkspl -p $(join(cfg.probes, ',')) -t $(join(cfg.targets, ',')) -e $(cfg.emax)
            $knots --tune $(cfg.tune) --event-generator-list $(cfg.generatorlist) $input
            --seed $(cfg.seed) -o $(cfg.output)`
end

# -o always: gntpc's own output names are made by code that only works for some inputs
Base.Cmd(cfg::ConvertConfig) = `gntpc -i $(cfg.events) -f $(cfg.format) -o $(outputfile(cfg))`

"""
    NuGENIE.writeinputs(cfg, workdir) -> String

Prepares the folder `workdir`, which must exist, to run `cfg`, and returns its
absolute path. It copies the input files there: a [`GenerationConfig`](@ref)'s
splines and flux file (see [`NuGENIE.writeflux`](@ref)), and a
[`SplineConfig`](@ref)'s input splines. A [`ConvertConfig`](@ref)'s event file must
be there already.
"""
function writeinputs(cfg::GenerationConfig, workdir::AbstractString)
    _linkinto(cfg.splines, workdir)
    writeflux(cfg.flux, workdir)
    return abspath(workdir)
end

# _copyinto for large files that are only read: a hard link, a second name for the same
# file, takes no time or space. Where that's impossible (another disk), it's copied.
function _linkinto(path, dir)
    dest = joinpath(_checkdir(dir), basename(path))
    ispath(dest) && return _copyinto(path, dir)
    try
        hardlink(realpath(path), dest)
    catch err
        err isa Base.IOError || rethrow()
        _copyinto(path, dir)
    end
    return dest
end

function writeinputs(cfg::SplineConfig, workdir::AbstractString)
    cfg.inputsplines === nothing || _copyinto(cfg.inputsplines, workdir)
    return _checkdir(workdir)
end

function writeinputs(cfg::ConvertConfig, workdir::AbstractString)
    dir = _checkdir(workdir)
    isfile(joinpath(dir, cfg.events)) ||
        throw(ArgumentError("there's no $(cfg.events) to convert in $dir"))
    return dir
end

"""
    NuGENIE.run!(backend, cfg::NuGENIE.AbstractConfig; workdir, log = "<program>.log",
                 dryrun = false) -> String

Runs `cfg`'s program on `backend` in the folder `workdir`: puts its input files there
([`NuGENIE.writeinputs`](@ref)), runs its command, and returns the path of the file
it writes ([`NuGENIE.outputfile`](@ref)).

With `dryrun = true` it only prints the command, quoted as for a shell, and returns
`nothing`.
"""
function run!(backend::AbstractBackend, cfg::AbstractConfig; workdir::AbstractString,
              log::AbstractString = first(Cmd(cfg).exec) * ".log", dryrun::Bool = false)
    cmd = Cmd(cfg)
    if dryrun
        println(Base.shell_escape_posixly(cmd))
        return nothing
    end
    dir = writeinputs(cfg, workdir)
    run!(backend, cmd; workdir = dir, log)
    output = joinpath(dir, outputfile(cfg))
    isfile(output) || error("$(first(cmd.exec)) finished, but didn't write $output")
    return output
end

# Shown as the command, quoted as for a POSIX shell so that it can be pasted into one
function Base.show(io::IO, ::MIME"text/plain", cfg::AbstractConfig)
    cmd = Cmd(cfg)
    println(io, nameof(typeof(cfg)), " for ", first(cmd.exec), ":")
    print(io, "  ", Base.shell_escape_posixly(cmd))
end
