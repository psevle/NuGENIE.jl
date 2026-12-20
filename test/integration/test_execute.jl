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
