# Running GENIE's programs: in a work folder, with a log, and a clear error if they fail
#
# GENIE writes its output files into the folder it runs in, and prints a lot (many
# MB for a long run). So each run gets a work folder, all its output goes to a log
# file there, and a failure becomes a GENIEError that shows the end of the log, where
# GENIE says what went wrong.

# How many of a log's last (non-empty) lines a GENIEError shows
const LOG_TAIL_LINES = 10

# How much of a log's end is read, in bytes: a whole log can be too large for the memory
const LOG_TAIL_BYTES = 100_000

# How often a running program's log is looked at, in seconds
const WATCH_INTERVAL = 2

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
| `hint` | what that probably means, or `nothing` |
"""
struct GENIEError <: Exception
    cmd::Cmd
    exitcode::Int
    log::String
    tail::Vector{String}
    hint::Union{String,Nothing}
end

function Base.showerror(io::IO, err::GENIEError)
    print(io, "GENIEError: `", join(err.cmd.exec, ' '), "` failed with exit code ",
          err.exitcode, "; the end of its log (", err.log, "):")
    for line in err.tail
        print(io, "\n    ", line)
    end
    err.hint === nothing || print(io, "\nHint: ", err.hint)
end

# What GENIE's messages mean, for GENIEError's hints
const HINTS = [
    r"No interaction could be selected" =>
        "GENIE found nothing that can happen at this energy, and would have tried forever. " *
        "Is the energy below the threshold, or does the event generator list have no " *
        "interactions for this probe and target?",
    r"No valid tune directory" => "this GENIE doesn't have that tune",
    r"Bad tune pattern" => "a tune's name looks like G18_02a_00_000",
    r"NGenerators does not exist in registry" =>
        "this GENIE doesn't have that event generator list",
    r"Input cross-section file .* does not exist" =>
        "the spline file isn't in the work folder",
    r"error while loading shared libraries" =>
        "the library path isn't complete: see GENIEEnvironment",
]

function _hint(text, exitcode)
    for (pattern, hint) in HINTS
        occursin(pattern, text) && return hint
    end
    exitcode == 137 && return "it was killed, often because the memory was full: try fewer " *
                             "jobs, or give the container's virtual machine more memory"
    return nothing
end

"""
    NuGENIE.run!(backend, cmd; workdir, log) -> String

Runs `cmd` on `backend` in the folder `workdir`, with everything it prints (output
and errors) written to the file `log` in `workdir`. Returns the log's path, or
throws a [`GENIEError`](@ref) if `cmd` fails.

While `cmd` runs its log is watched: if GENIE is trying the same event over and over,
which it does forever if nothing can happen at that energy, it's stopped.

`workdir` must exist. With a [`ContainerBackend`](@ref) on macOS it must also be in
your home folder, the only folder Colima shares with its virtual machine.
"""
function run!(backend::AbstractBackend, cmd::Cmd; workdir::AbstractString,
              log::AbstractString)
    _checkdir(workdir)
    _checkmount(backend, workdir)
    logpath = joinpath(workdir, log)
    process = open(logpath, "w") do io
        process = run(pipeline(ignorestatus(command(backend, cmd; workdir));
                                stdout = io, stderr = io); wait = false)
        watch = Timer(WATCH_INTERVAL; interval = WATCH_INTERVAL) do _
            _isstuck(_logend(logpath)) && kill(process)
        end
        try
            wait(process)
        finally
            close(watch)
            process_running(process) && kill(process)       # interrupted: don't leave it running
        end
        process
    end
    if !success(process)
        # As shells report it: 128 + n for a process stopped by signal n
        code = process.termsignal != 0 ? 128 + process.termsignal : process.exitcode
        text = _logend(logpath)
        lines = filter(line -> !isempty(strip(line)), split(text, '\n'))
        throw(GENIEError(cmd, code, logpath, last(lines, LOG_TAIL_LINES), _hint(text, code)))
    end
    return logpath
end

# The end of a log: its last LOG_TAIL_BYTES bytes, or all of it if it's shorter
function _logend(path)
    return open(path) do io
        seek(io, max(0, filesize(io) - LOG_TAIL_BYTES))
        read(io, String)
    end
end

# Whether GENIE is trying the same event forever. Each failed try takes about 600 bytes of
# log, and an event several kB, so 100 of them in 100 kB leave no room for any event.
_isstuck(text) = count("No interaction could be selected", text) >= 100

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
