@testset "Generating events in jobs" begin
    genie = GENIEInstall(ContainerBackend("nugenie/genie:3.08.00"))
    dir = mktempdir(mkpath(joinpath(pkgdir(NuGENIE), "output")))
    cfg = GenerationConfig(probe = :numu, target = :O16, flux = Mono(1), nevents = 9,
                           tune = "G18_02a_00_000", seed = 1, generatorlist = "CCQE",
                           splines = joinpath(pkgdir(NuGENIE), "test", "fixtures",
                                              "xsec_O16_numu_CC.xml"))
    run = generate(genie, cfg, joinpath(dir, "run"); jobs = 2)
    energies(path) = collect(GSTFile(path).El)      # the muons'
    first, second = energies.(outputfiles(run, :gst))
    @test (length(first), length(second)) == (5, 4)
    @test isdisjoint(first, second)

    # A job is an ordinary gevgen: its own config alone gives the same events
    again = generate(genie, run.jobs[2], joinpath(dir, "again"))
    @test energies(only(outputfiles(again, :gst))) == second
end
