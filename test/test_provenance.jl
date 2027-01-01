# Stands in for gevgen and gntpc: writes an empty output file, counts the programs run, and
# fails for the run numbers in `broken`, leaving half a file as an interruption would
struct StandInRun <: NuGENIE.AbstractBackend
    broken::Vector{Int}
    asked::Vector{String}
end

function NuGENIE.command(backend::StandInRun, cmd::Cmd; workdir = nothing)
    program, number = first(cmd.exec), last(cmd.exec)
    push!(backend.asked, program)
    output = program == "gevgen" ? "gntp.$number.ghep.root" : number      # gntpc: -o output
    touch(joinpath(workdir, output))
    program == "gevgen" && parse(Int, number) in backend.broken &&
        return Cmd(`sh -c 'exit 1'`; dir = workdir)
    return Cmd(`true`; dir = workdir)
end

@testset "Provenance" begin
    xsec = joinpath(pkgdir(NuGENIE), "test", "fixtures", "xsec_O16_numu_CC.xml")
    config(; flux = Mono(1), seed = 42) =
        GenerationConfig(; probe = :numu, target = :O16, flux, seed, tune = "G18_02a_00_000",
                         splines = xsec, nevents = 10, generatorlist = "CC")
    install(backend) = GENIEInstall(backend, "/opt/genie", v"3.8.0", v"6.34.0", String[],
                                    [Tune("G18_02a_00_000")], ["CC"])

    @testset "The record" begin
        run = generate(install(StandInRun([], [])), config(), mktempdir(); jobs = 2)
        record = NuGENIE.runrecord(run)
        @test record["nugenie"] == string(pkgversion(NuGENIE))
        @test record["root"] == "6.34.0"
        @test occursin("StandInRun", record["backend"])
        request = record["request"]
        @test request["genie"] == "3.8.0"
        @test request["commands"] == [Base.shell_escape_posixly(Cmd(job)) for job in run.jobs]
        @test request["splines"] == NuGENIE._filehash(xsec)
        @test request["flux"] == "none"
        job = NuGENIE.TOML.parsefile(joinpath(run.dir, "job_2", "job.toml"))
        @test job["converted"] == ["gst"]
        @test job["seconds"] >= 0
    end

    @testset "Going on with a run" begin
        dir = mktempdir()
        backend = StandInRun([1], [])       # the second job, with run number 1, fails
        genie = install(backend)
        @test_logs (:warn,) @test_throws GENIEError generate(genie, config(), dir; jobs = 2)
        @test sort(backend.asked) == ["gevgen", "gevgen", "gntpc"]
        # Its events file is there, but isn't taken for a finished one
        @test isfile(joinpath(dir, "job_2", "gntp.1.ghep.root"))

        empty!(backend.broken)
        empty!(backend.asked)
        run = generate(genie, config(), dir; jobs = 2)
        @test backend.asked == ["gevgen", "gntpc"]            # only the second job
        @test all(isfile, outputfiles(run, :gst))

        empty!(backend.asked)
        generate(genie, config(), dir; jobs = 2)
        @test isempty(backend.asked)                          # nothing left to do
        run = generate(genie, config(), dir; jobs = 2, formats = [:rootracker])
        @test backend.asked == ["gntpc", "gntpc"]             # only converted
        @test all(isfile, outputfiles(run, :rootracker))
    end

    @testset "Another run's folder" begin
        genie = install(StandInRun([], []))
        dir = mktempdir()
        flux(values) = config(flux = HistFlux([0.5, 1, 2], values))
        generate(genie, flux([2, 1]), dir)
        @test NuGENIE.runrecord(generate(genie, flux([2, 1]), dir)) isa Dict
        # The command is the same, but not the contents of the flux file
        @test_throws ArgumentError generate(genie, flux([1, 2]), dir)
        @test_throws ArgumentError generate(genie, config(), dir)
        @test_throws ArgumentError generate(genie, flux([2, 1]), dir; jobs = 2)
        # Nor in a folder with other files, which are left alone
        other = mktempdir()
        write(joinpath(other, "thesis.tex"), "precious")
        @test_throws ArgumentError generate(genie, config(), other)
        @test readdir(other) == ["thesis.tex"]
    end

    @testset "Fluxes from files" begin
        path = joinpath(mktempdir(), "flux.txt")
        write(path, "0.5 1\n2 1\n")
        before = NuGENIE._fluxhash(FluxFile(path, 0.5, 2))
        write(path, "0.5 1\n2 2\n")
        @test NuGENIE._fluxhash(FluxFile(path, 0.5, 2)) != before
    end
end
