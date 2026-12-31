@testset "Running GENIE in the container" begin
    container = ContainerBackend("nugenie/genie:3.08.00")
    # In the package's output folder (git-ignored), inside the home folder for Colima
    workdir = mktempdir(mkpath(joinpath(pkgdir(NuGENIE), "output")))

    log = NuGENIE.run!(container, `genie-config --version`; workdir, log = "version.log")
    @test readchomp(log) == "3.08.00"

    # A bad tune: GENIE's own message ends up in the error
    err = try
        NuGENIE.run!(container, `gevgen --tune XX_bad`; workdir, log = "badtune.log")
    catch e
        e
    end
    @test err isa GENIEError
    @test err.exitcode == 64
    @test any(occursin("Bad tune pattern XX_bad", line) for line in err.tail)
end

@testset "GENIE below threshold is stopped" begin
    container = ContainerBackend("nugenie/genie:3.08.00")
    workdir = mktempdir(mkpath(joinpath(pkgdir(NuGENIE), "output")))
    # ν_μ CCQE needs about 0.11 GeV, for the muon's mass
    cfg = GenerationConfig(probe = :numu, target = :O16, flux = Mono(0.05), nevents = 1,
                           tune = "G18_02a_00_000", seed = 1, generatorlist = "CCQE",
                           splines = joinpath(pkgdir(NuGENIE), "test", "fixtures",
                                              "xsec_O16_numu_CC.xml"))
    err = try
        NuGENIE.run!(container, cfg; workdir)
    catch e
        e
    end
    @test err isa GENIEError
    @test occursin("below the threshold", err.hint)
    # The container has stopped too: nothing writes to the log any more
    size = filesize(err.log)
    sleep(2)
    @test filesize(err.log) == size
end
