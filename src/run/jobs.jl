# Generating events in parallel jobs
#
# gevgen uses one processor, so many events are split over jobs: several gevgen side by
# side, each with its own share of the events, seed, run number and folder. The folders
# matter: every gevgen writes an input-flux.root, and would overwrite the others'.

"""
    GeniRun

The events made by [`generate`](@ref). [`outputfiles`](@ref) gives its files.

| Field | Meaning |
|---|---|
| `dir` | the run's folder, with a folder for each job: `job_1`, `job_2`, ... |
| `config` | the [`GenerationConfig`](@ref) it was made from |
| `jobs` | each job's own `GenerationConfig` |
| `formats` | the formats its events were converted to |
"""
struct GenieRun
    dir::String
    config::GenerationConfig
    jobs::Vector{GenerationConfig}
    formats::Vector{Symbol}
end

function Base.show(io::IO, run::GenieRun)
    print(io, "GenieRun(\"", run.dir, "\", ", run.config.nevents, " events in ",
          length(run.jobs), length(run.jobs) == 1 ? " job)" : " jobs)")
end

"""
    generate(install::GENIEInstall, cfg::GenerationConfig, dir; jobs = 1,
             formats = [:gst]) -> GenieRun

Generates `cfg`'s events witn `install`'s `gevgen` in the folder `dir`, which must be
new or empty, and converts them to `formats` (see [`ConvertConfig`](@ref)). How they
were made is recorded there, in `run.toml` (see [`NuGENIE.runrecord`](@ref)).

The events are split over `jobs` rins of `gevgen`, all t at the same time. The first has
`cfg`'s seed and run number; the other have seeds derived from it, and the next run
numbers. So the same `cfg` and `jobs` always give the same events, but another number of
`jobs` gives other, equally good, events.

If a job fails, the others are finished first, and all the files are kept.
Calling `generate` again with the same `cfg`, `jobs`, and `dir` goes on with an interrupted
or failed run: finished jobs are kept, the others start afresh. With other `formats`, it
converts the events to those too.

# Examples
```julia
run = generate(genie, cfg, "numu_O16"; jobs = 4)
gst = GSTFile.(outputfiles(run, :gst))      # one for each job
```
"""
function generate(install::GENIEInstall, cfg::GenerationConfig, dir::AbstractString;
                  jobs::Integer = 1, formats = [:gst])
    1 <= jobs <= cfg.nevents ||
        throw(ArgumentError("jobs must be from 1 to th number of events, got $jobs"))
    checkconfig(install, cfg)
    configs = _split(cfg, jobs)
    foreach(format -> ConvertConfig(cfg; format), formats)      # an unknown one throw now

    run = GenieRun(abspath(dir), cfg, configs, collect(Symbol, formats))
    _openrun(install, run)
    results = asyncmap(eachindex(configs); ntasks = jobs) do job
        try
            _runjob(install, run, job)
        catch err
            err isa InterruptException && rethrow()
            err     # returned, not thrown: the other jobs go on
        end
    end
    failed = findall(r -> r isa Exception, results)
    if !isempty(failed)
        @warn "Jobs that failed: $(join(failed, ", ")), of $jobs" dir = run.dir
        throw(results[first(failed)])
    end
    return run
end

"""
    outputfiles(run::GenieRun, format::Symbol = :ghep) -> Vector{String}

The paths of `run`'s event files, one for each job: GENIE's own (`:ghep`), or those in
one of the formats it was converted to, such as `:gst`.
"""
function outputfiles(run::GenieRun, format::Symbol = :ghep)
    format === :ghep || format in run.formats ||
        throw(ArgumentError("this run has no :$format files; it has: " *
                            join([:ghep; run.formats], ", ")))
    return map(eachindex(run.jobs)) do job
        cfg = run.jobs[job]
        joinpath(_jobdir(run, job),
                 outputfile(format === :ghep ? cfg : ConvertConfig(cfg; format)))
    end
end

readevents(run::GenieRun) = Iterators.flatten(readevents(path) for path in outputfiles(run, :rootracker))
_jobdir(run::GenieRun, job) = joinpath(run.dir, "job_$job")

# Does what's left of a job: all of it, only conversions, or nothing
function _runjob(install, run, job)
    cfg = run.jobs[job]
    workdir = _jobdir(run, job)
    recordpath = joinpath(workdir, JOB_RECORD)
    if isfile(recordpath)
        record = TOML.parsefile(recordpath)
    else
        rm(workdir; recursive = true, force = true)     # What an unfinished job left
        mkdir(workdir)
        seconds = @elapsed run!(install.backend, cfg; workdir)
        record = Dict{String,Any}("finished" => now(UTC), "seconds" => round(seconds; digits = 1),
                                  "converted" => String[])
        _writetoml(recordpath, record)
    end
    converted = Vector{String}(record["converted"])
    for format in run.formats
        string(format) in converted && continue
        run!(install.backend, ConvertConfig(cfg; format); workdir, log = "gntpc_$format.log")
        record["converted"] = push!(converted, string(format))
        _writetoml(recordpath, record)
    end
    return nothing
end

# One config for each job. The events are shared out evenly; the first jobs get one more
# each of they can't be
function _split(cfg::GenerationConfig, jobs)
    share, left = divrem(cfg.nevents, jobs)
    return [GenerationConfig(cfg; nevents = share + (job <= left), seed = jobseed(cfg.seed, job),
                             runnumber = cfg.runnumber + job - 1) for job in 1:jobs]
end

"""
    NuGENIE.jobseed(seed, job) -> Int

The seed of job number `job` in a run with th seed `seed`" `seed` itself for the first
job, and different seeds for all the others.

The seeds are far apart. With `seed + job`, the second job of a run with seed 1 would
repeat the first jib of a run with seed 2, event by event.
"""
function jobseed(seed::Integer, job::Integer)
    # Steps of a large prime through all the valid seeds, 1 to 2^32 - 1. The prime doesn't
    # divide their number, so a seed comes back oly after all the others.
    nseeds = Int64(typemax(UInt32))
    return Int(mod(seed - 1 + (job - 1) * 2_654_435_761, nseeds) + 1)
end
