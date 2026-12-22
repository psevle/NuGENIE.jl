# A backend that stands in for GENIE: whatever the command, it runs `standin` in the
# work folder instead, and counts how often it's asked to
struct StandInBackend <: NuGENIE.AbstractBackend
    standin::Cmd
    calls::Ref{Int}
end
StandInBackend(standin::Cmd) = StandInBackend(standin, Ref(0))

function NuGENIE.command(backend::StandInBackend, ::Cmd; workdir = nothing)
    backend.calls[] += 1
    return Cmd(backend.standin; dir = workdir)
end

@testset "Getting splines" begin
    xsec = joinpath(pkgdir(NuGENIE), "test", "fixtures", "xsec_O16_numu_CC.xml")
    cfg = SplineConfig(probes = :numu, targets = :O16, tune = "G18_02a_00_000", emax = 10,
                       seed = 1, generatorlist = "CC", output = "xsec.xml")
    install(backend; lists = ["CC"]) =
        GENIEInstall(backend, "/opt/genie", v"3.8.0", v"6.34.0", String[],
                     [Tune("G18_02a_00_000")], lists)

    @testset "Computed once, then found" begin
        dir = mktempdir()
        backend = StandInBackend(`cp $xsec xsec.xml`)
        path = @test_logs (:info,) getsplines(install(backend), cfg; dir)
        @test read(path) == read(xsec)
        @test path == NuGENIE.findsplines(cfg, v"3.8.0"; dir)
        @test readdir(dir) == [NuGENIE.cachekey(cfg, v"3.8.0")]   # no work folder left

        @test (@test_logs getsplines(install(backend), cfg; dir)) == path   # no message
        @test backend.calls[] == 1
    end

    @testset "Failures" begin
        # The work folder is kept, with the log, and nothing is stored
        dir = mktempdir()
        backend = StandInBackend(`sh -c 'echo no luck; exit 1'`)
        @test_logs (:info,) @test_throws GENIEError getsplines(install(backend), cfg; dir)
        workdir = only(readdir(dir; join = true))
        @test read(joinpath(workdir, "gmkspl.log"), String) == "no luck\n"
        @test NuGENIE.findsplines(cfg, v"3.8.0"; dir) === nothing

        # Something this GENIE can't make: nothing runs
        dir = mktempdir()
        @test_throws ArgumentError getsplines(install(backend; lists = ["CCQE"]), cfg; dir)
        @test backend.calls[] == 1
        @test isempty(readdir(dir))
    end
end
