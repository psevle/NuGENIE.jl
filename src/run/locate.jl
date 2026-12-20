# What a GENIE install is and has: versions, programs, tunes, generator lists
#
# Everything is asked through a backend with ordinary commands (printenv, ls, find,
# cat, genie-config, root-config), so the same code works for a local install and
# for one in a container. Paths here are as the backend sees them, e.g. /opt/genie/ in
# the container, so they're joined as strings ("$path/config"), not with joinpath.

"""
    GENIEInstall(backend = LocalBackend())

A GENIE install, as seen through `backend`. GENIE and ROOT are asked once, when it
is made (about a second in a container).

| Field | Example | Meaning |
|---|---|---|
| `backend` | `ContainerBackend("nugenie/genie:3.08.00")` | where GENIE's programs run |
| `path` | `"/opt/genie"` | `\$GENIE`, as the backend sees it |
| `version` | `v"3.8.0"` | GENIE's version (`genie-config --version`) |
| `rootversion` | `v"6.34.0"` | ROOT's version (`root-config --version`) |
| `programs` | `["gevgen", "gmkspl", …]` | the programs in `\$GENIE/bin` |
| `tunes` | `[Tune("AR23_20i_00_000"), …]` | the tunes in `\$GENIE/config`; see [`hastune`](@ref) |
| `generatorlists` | `["Default", "CC", "CCQE", …]` | names for `--event-generator-list` |

With `LocalBackend()`, `GENIE` must be set and GENIE's and ROOT's programs must be
on the `PATH`. Throws an error if a command fails: GENIE isn't installed, the image
doesn't exist, Docker isn't running...

!!! note
    Only `\$GENIE/config` is searched for tunes, not the extra folders GENIE also
    searches when `\$GXMLPATH` is set. `generatorlists` holds the lists all tunes
    share, plus `Default`, which each tune defines for itself; a few dark-matter
    tunes (`GDM18_*`) define more.

# Examples
```julia
julia> genie = GENIEInstall(ContainerBackend("nugenie/genie:3.08.00"))
GENIEInstall(GENIE 3.8.0 at /opt/genie, ROOT 6.34.0, 96 tunes, 78 generator lists)

julia> hastune(genie, "AR23_20i_00_000")
true
```
"""
struct GENIEInstall{B<:AbstractBackend}
    backend::B
    path::String
    version::VersionNumber
    rootversion::VersionNumber
    programs::Vector{String}
    tunes::Vector{Tune}
    generatorlists::Vector{String}
end

function GENIEInstall(backend::AbstractBackend = LocalBackend())
    path = _output(backend, `printenv GENIE`)
    config = "$path/config"
    # These don't depend on each other: run them all at once, each in its own task
    cmds = [`genie-config --version`, `root-config --version`, `ls $path/bin`,
            `find $config -mindepth 1 -maxdepth 2 -type d`,
            `cat $config/EventGeneratorListAssembler.xml`]
    version, rootversion, programs, dirs, xml = asyncmap(cmd -> _output(backend, cmd), cmds)
    # The automatic constructor of a parametric struct doesn't convert its arguments,
    # so each must have its field's exact type: String.(...) for split's SubStrings
    return GENIEInstall(backend, path, VersionNumber(version), VersionNumber(rootversion),
                        String.(split(programs)), _parse_tunes(dirs, config),
                        _parse_generatorlists(xml))
end

function Base.show(io::IO, install::GENIEInstall)
    print(io, "GENIEInstall(GENIE ", install.version, " at ", install.path,
          ", ROOT ", install.rootversion, ", ", length(install.tunes), " tunes, ",
          length(install.generatorlists), " generator lists)")
end

"""
    hastune(install, tune) -> Bool

Whether the GENIE `install` has `tune` (a [`Tune`](@ref) or its name), by GENIE's
own rule: its model configuration must be there and, if it is tuned, its own folder.

# Examples
```julia
julia> hastune(genie, "G18_02a_00_000")     # needs only config/G18_02a/
true

julia> hastune(genie, "G18_02a_02_11b")     # needs config/G18_02a/G18_02a_02_11b/
true
```
"""
function hastune(install::GENIEInstall, tune)
    tune = Tune(tune)
    istuned(tune) && return tune in install.tunes
    return any(t -> t.cmc == tune.cmc, install.tunes)
end

# The output of `cmd` run on `backend`, without the final newline, as a String
# (readchomp gives a SubString). If it can't be run or fails, an error that says
# what was run where.
function _output(backend::AbstractBackend, cmd::Cmd)
    try
        return String(readchomp(command(backend, cmd)))
    catch err
        err isa ProcessFailedException || err isa Base.IOError || rethrow()
        error("`$(join(cmd.exec, ' '))` failed on $backend: is GENIE installed and set up there?")
    end
end

# The tunes are a list of folders under `config`, one path per line, as `find` gives:
# config/<CMC>/ holds the untuned tune <CMC>_00_000, config/<CMC>/<tune>/ a tuned one.
function _parse_tunes(dirs::AbstractString, config::AbstractString)
    tunes = Tune[]
    for dir in split(dirs, '\n'; keepempty = false)
        parts = split(chopprefix(dir, config * "/"), '/')
        name = length(parts) == 1 ? parts[1] * "_00_000" : parts[2]
        occursin(TUNE_REGEX, name) || continue
        tune = Tune(name)
        tune.cmc == parts[1] && push!(tunes, tune)
    end
    return sort!(tunes; by = tune -> tune.name)
end

# The generator lists in GENIE's EventGeneratorListAssembler.xml, one
# <param_set name="..."> each, after "Default", which each tune defines for itself.
function _parse_generatorlists(xml::AbstractString)
    doc = EzXML.parsexml(xml)
    return ["Default"; [node["name"] for node in EzXML.findall("//param_set", doc)]]
end
