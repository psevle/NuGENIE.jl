# Provenance: a record, in each run's folder, of how its events were made
#
#   <run>/run.toml          what was asked for, and with which programs: written first
#   <run>/job_1/job.toml    that hob's events are complete: written last
#
# The first makes a run reproducible. Together they let `generate` go on with a run that
# was interrupted: a job without its job.toml isn't complete, whatever files it left.

const RUN_RECORD = "run.toml"
const JOB_RECORD = "job.toml"

"""
    NuGENIE.runrecord(run::GenieRun) -> Dict{String,Any}

How `run`'s events were made, as recorded in its `run.toml`:

- `created` (UTC), `host`, `backend`, and the versions `nugenie`, `julia` and `root`
- `request`, all that decides the events: the `genie` version, each job's `commands`, and
  SHA-256 hashes of the `splines` file and, for a [`HistFlux`](@ref) or a
  [`FluxFile`](@ref), of the `flux`.
"""
runrecord(run::GenieRun) = TOML.parsefile(joinpath(run.dir, RUN_RECORD))

# Records a new run, or checks that the folder has this very run, to go with
function _openrun(install, run)
    path = joinpath(run.dir, RUN_RECORD)
    request = Dict{String,Any}(
        "genie" => string(install.version),
        "commands" => [Base.shell_escape_posixly(Cmd(cfg)) for cfg in run.jobs],
        "splines" => _filehash(run.config.splines),
        "flux" => _fluxhash(run.config.flux))
    if isfile(path)
        runrecord(run)["request"] == request ||
            throw(ArgumentError("the folder $(run.dir) has another run, made from another " *
                                "config or number of jobs: give each run a new folder"))
        return nothing
    end
    isempty(readdir(mkpath(run.dir))) ||
        throw(ArgumentError("the folder $(run.dir) isn't empty: give each run a new one"))
    _writetoml(path, Dict{String,Any}(
        "created" => now(UTC),
        "host" => gethostname(),
        "backend" => repr(install.backend),
        "nugenie" => string(pkgversion(@__MODULE__)),
        "julia" => string(VERSION),
        "root" => string(install.rootversion),
        "request" => request))
    return nothing
end

# What a flux adds to gevgen's command: the contents of its file, if it has one
_fluxhash(::AbstractFlux) = "none"
_fluxhash(flux::HistFlux) = bytes2hex(sha256(repr((flux.edges, flux.values))))
_fluxhash(flux::FluxFile) = _filehash(flux.path)

# Written under another name first: an interruption can't leave half a record
function _writetoml(path, record)
    open(io -> TOML.print(io, record; sorted = true), path * ".new", "w")
    mv(path * ".new", path; force = true)
end
