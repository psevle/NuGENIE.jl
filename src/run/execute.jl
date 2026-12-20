# Running GENIE's programs: in a work folder, with a log, and a clear error if they fail
#
# GENIE writes its output files into the folder it runs in, and prints a lot (many
# MB for a long run). So each run gets a work folder, all its output goes to a log
# file there, and a failure becomes a GENIEError that shows the end of the log, where
# GENIE says what went wrong.

# How many of a log's last (non-empty) lines a GENIEError shows
const LOG_TAIL_LINES = 10

"""
    GENIEError <: Exception

A GENIE program failed: [`NuGENIE.run!`](@ref) throws this when a command ends with
a non-zero exit code.

| Field | Meaning |
|---|---|
| `cmd` | the command, as given to `run!` (before the backend wrapped it) |
| `exitcode` | its exit code; 128 + n if it was stopped by signal n |
| `log` | the path of its log file |
| `tail` | the log's last non-empty lines, where GENIE says what went wrong |
"""
struct GENIEError <: Exception
    cmd::Cmd
    exitcode::Int
    log::String
    tail::Vector{String}
end

function Base.showerror(io::IO, err::GENIEError)
    print(io, "GENIEError: `", join(err.cmd.exec, ' '), "` failed with exit code ",
          err.exitcode, "; the end of its log (", err.log, "):")
    for line in err.tail
        print(io, "\n    ", line)
    end
end

"""
    NuGENIE.run!(backend, cmd; workdir, log) -> String

Runs `cmd` on `backend` in the folder `workdir`, with everything it prints (output
and errors) written to the file `log` in `workdir`. Returns the log's path, or
throws a [`GENIEError`](@ref) if `cmd` fails.

`workdir` must exist. With a [`ContainerBackend`](@ref) on macOS it must also be in
your home folder, the only folder Colima shares with its virtual machine.
"""
function run!(backend::AbstractBackend, cmd::Cmd; workdir::AbstractString,
              log::AbstractString)
    _checkdir(workdir)
    _checkmount(backend, workdir)
    logpath = joinpath(workdir, log)
    process = open(logpath, "w") do io
        run(pipeline(ignorestatus(command(backend, cmd; workdir)); stdout = io, stderr = io))
    end
    if !success(process)
        # As shells report it: 128 + n for a process stopped by signal n
        code = process.termsignal != 0 ? 128 + process.termsignal : process.exitcode
        lines = filter(line -> !isempty(strip(line)), readlines(logpath))
        throw(GENIEError(cmd, code, logpath, last(lines, LOG_TAIL_LINES)))
    end
    return logpath
end

# A container can only use a work folder its runtime shares with it. With Colima
# (macOS) that's the home folder: anywhere else the folder is empty inside the
# container, and what GENIE writes there is lost without an error.
_checkmount(::AbstractBackend, workdir) = nothing

function _checkmount(::ContainerBackend, workdir)
    Sys.isapple() || return nothing
    home = realpath(homedir())
    if !startswith(realpath(workdir) * "/", home * "/")
        throw(ArgumentError("a container's work folder must be in your home folder " *
                            "($home) on macOS, but \"$workdir\" isn't"))
    end
    return nothing
end
