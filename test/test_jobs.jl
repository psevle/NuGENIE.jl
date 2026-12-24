# A backend that stands in for gevgen and gntpc: writes the file they would, containing
# the command, and fails for the run number `broken`
struct StandInGevgen <: NuGENIE.AbstractBackend
    broken::Int
end

function NuGENIE.command(backend::StandInGevgen, cmd::Cmd; workdir = nothing)
    words = cmd.exec
    if words[1] == "gevgen"
        last(words) == string(backend.broken) &&
            return Cmd(`sh -c 'echo no luck; exit 1'`; dir = workdir)
        output = "gntp.$(last(words)).ghep.root"
    else
        output = last(words)      # gntpc ... -o output
    end
    write(joinpath(workdir, output), join(words, ' '))
    return Cmd(`true`; dir = workdir)
end

@testset "Generating in jobs" begin
    xsec = joinpath(pkgdir(NuGENIE), "test", "fixtures", "xsec_O16_numu_CC.xml")
    cfg = GenerationConfig(probe = :numu, target = :O16, flux = Mono(1), seed = 42,
                           tune = "G18_02a_00_000", splines = xsec, nevents = 10,
                           generatorlist = "CC", runnumber = 5)
    install(backend) = GENIEInstall(backend, "/opt/genie", v"3.8.0", v"6.34.0", String[],
                                    [Tune("G18_02a_00_000")], ["CC"])
    genie = install(StandInGevgen(-1))

    @testset "Copies of a config" begin
        copy = GenerationConfig(cfg; seed = 7)
        @test (copy.seed, copy.nevents, copy.runnumber) == (7, 10, 5)
        @test copy.splines == cfg.splines
        @test_throws ArgumentError GenerationConfig(cfg; seed = 0)
        @test_throws ArgumentError GenerationConfig(cfg; nevents = 0)
        @test_throws ArgumentError GenerationConfig(cfg; runnumber = -1)
    end

    @testset "Seeds" begin
        largest = 2^32 - 1
        @test NuGENIE.jobseed(42, 1) == 42
        # All different, valid, and no overlap with the neighbouring seeds' runs
        seeds = [NuGENIE.jobseed(seed, job) for seed in 1:20, job in 1:1000]
        @test allunique(seeds)
        @test all(s -> 1 <= s <= largest, seeds)
        @test NuGENIE.jobseed(largest, 1) == largest
        @test 1 <= NuGENIE.jobseed(largest, 2) <= largest
        @test NuGENIE.jobseed(42, 2) == 2654435803      # written out: it must never change
        @test gcd(2_654_435_761, largest) == 1
    end

    @testset "Jobs and their files" begin
        dir = joinpath(mktempdir(), "run")
        run = generate(genie, cfg, dir; jobs = 3, formats = [:gst, :rootracker])
        @test [job.nevents for job in run.jobs] == [4, 3, 3]
        @test [job.runnumber for job in run.jobs] == [5, 6, 7]
        @test [job.seed for job in run.jobs] == NuGENIE.jobseed.(42, 1:3)
        @test outputfiles(run) == [joinpath(dir, "job_$i", "gntp.$(i + 4).ghep.root") for i in 1:3]
        @test outputfiles(run, :gst)[2] == joinpath(dir, "job_2", "gntp.6.gst.root")
        @test all(isfile, [outputfiles(run); outputfiles(run, :gst); outputfiles(run, :rootracker)])
        @test read(outputfiles(run)[3], String) == join(Cmd(run.jobs[3]).exec, ' ')
        @test_throws ArgumentError outputfiles(run, :gxml)
        @test repr(run) == "GenieRun($(repr(dir)), 10 events in 3 jobs)"

        # One job: exactly the config
        @test Cmd(only(generate(genie, cfg, mktempdir()).jobs)) == Cmd(cfg)
    end

    @testset "Failures" begin
        dir = mktempdir()
        broken = install(StandInGevgen(5))      # the first job
        @test_logs (:warn,) @test_throws GENIEError generate(broken, cfg, dir; jobs = 2)
        @test isfile(joinpath(dir, "job_2", "gntp.6.gst.root"))      # finished all the same
        @test read(joinpath(dir, "job_1", "gevgen.log"), String) == "no luck\n"

        @test_throws ArgumentError generate(genie, cfg, dir)         # not empty
        new = joinpath(mktempdir(), "new")
        @test_throws ArgumentError generate(genie, cfg, new; jobs = 0)
        @test_throws ArgumentError generate(genie, cfg, new; jobs = 11)
        @test_throws ArgumentError generate(genie, cfg, new; formats = [:nonsense])
        @test !ispath(new)
    end
end
