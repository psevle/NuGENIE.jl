# Backends: where GENIE's programs run
#
# NuGENIE builds GENIE commands as Julia commands (Cmd), e.g. `gevgen -n 1000 ...`.
# A backend decides where they run: on this machine (LocalBackend) or in a container
# (ContainerBackend). command(backend, cmd) gives the command that actually runs.

"""
    AbstractBackend

Where GENIE's programs run. Each backend has a method of
[`command(backend, cmd; workdir)`](@ref NuGENIE.command).

See also [`LocalBackend`](@ref), [`ContainerBackend`](@ref).
"""
abstract type AbstractBackend end

"""
    LocalBackend()
    LocalBackend(env::GENIEEnvironment)

Runs GENIE's programs directly on this machine.

- `LocalBackend()`: in the current environment, so GENIE must be set up already
  (`GENIE` set, its programs on the `PATH`, the library path set).
- `LocalBackend(env)`: each command also gets the variables for the install `env`
  describes (see [`GENIEEnvironment`](@ref)). Julia's own `ENV` stays as it is.

!!! note "macOS"
    macOS removes `DYLD_LIBRARY_PATH` from the environment of its own programs,
    such as `/bin/sh` and everything they start. NuGENIE starts GENIE's programs
    directly, so the variable gets to them; wrapped in `sh -c` it wouldn't.
"""
struct LocalBackend <: AbstractBackend
    env::Union{GENIEEnvironment,Nothing}
end

LocalBackend() = LocalBackend(nothing)

Base.show(io::IO, backend::LocalBackend) =
    backend.env === nothing ? print(io, "LocalBackend()") :
                              print(io, "LocalBackend(", backend.env, ")")

"""
    ContainerBackend(image; runtime = "docker", platform = "linux/amd64")

Runs GENIE's programs in a container made from `image`: a new container for each
command, removed when the command ends.

- `runtime`: the container program, `"docker"` (also with Colima) or `"podman"`,
  which takes the same options.
- `platform`: the image's platform. NuGENIE's image is `linux/amd64` only; on Apple
  Silicon it runs through Rosetta. `nothing` leaves the option out.

!!! warning "Colima: work folders must be in your home folder"
    Colima shares only your home folder with its virtual machine. A work folder
    anywhere else (such as `/tmp`) is empty in the container, and what GENIE writes
    there never reaches your Mac, with no error.
"""
struct ContainerBackend <: AbstractBackend
    image::String
    runtime::String
    platform::Union{String,Nothing}
end

ContainerBackend(image::AbstractString; runtime::AbstractString = "docker",
                 platform::Union{AbstractString,Nothing} = "linux/amd64") =
    ContainerBackend(image, runtime, platform)

# Where the work folder is mounted in a container (also the image's WORKDIR)
const CONTAINER_WORKDIR = "/work"

"""
    NuGENIE.command(backend, cmd; workdir = nothing) -> Cmd

The command that runs `cmd` on `backend`, in the folder `workdir` if one is given
(it must exist).

| Backend | Result |
|---|---|
| `LocalBackend()` | `cmd` itself, run in `workdir` |
| `ContainerBackend(image)` | `docker run --rm --init … image cmd`, with `workdir` mounted at `/work` in the container and the command run there |

In a container GENIE sees the work folder as `/work`, so paths in `cmd` should be
relative to it. Only the words of `cmd` go into the container, not an environment
or folder set on it.

# Examples
```jldoctest
julia> backend = ContainerBackend("nugenie/genie:3.08.00");

julia> NuGENIE.command(backend, `genie-config --version`)
`docker run --rm --init --platform linux/amd64 nugenie/genie:3.08.00 genie-config --version`
```
"""
function command end

function command(backend::LocalBackend, cmd::Cmd;
                 workdir::Union{AbstractString,Nothing} = nothing)
    if backend.env !== nothing
        cmd = addenv(cmd, environment(backend.env)...)
    end
    workdir === nothing && return cmd
    return Cmd(cmd; dir = _checkdir(workdir))
end

function command(backend::ContainerBackend, cmd::Cmd;
                 workdir::Union{AbstractString,Nothing} = nothing)
    # --init: without it GENIE ignores being told to stop, and goes on in the background
    options = ["--rm", "--init"]
    if backend.platform !== nothing
        append!(options, ["--platform", backend.platform])
    end
    if workdir !== nothing
        mount = "$(_checkdir(workdir)):$CONTAINER_WORKDIR"
        append!(options, ["-v", mount, "-w", CONTAINER_WORKDIR])
    end
    # A vector or a Cmd interpolated into a Cmd is spliced in, one word per element
    return `$(backend.runtime) run $options $(backend.image) $cmd`
end

# The absolute path of a folder that must exist
function _checkdir(dir::AbstractString)
    isdir(dir) || throw(ArgumentError("work folder \"$dir\" doesn't exist"))
    return abspath(dir)
end
