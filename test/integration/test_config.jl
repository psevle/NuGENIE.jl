# A GenerationConfig's command, run by the container's GENIE
@testset "Generating events from a config" begin
    container = ContainerBackend("nugenie/genie:3.08.00")
    genie = GENIEInstall(container)
    cfg = GenerationConfig(probe = :numu, target = :O16, flux = Mono(1),
                           tune = "G18_02a_00_000", nevents = 5, seed = 1,
                           splines = joinpath(pkgdir(NuGENIE), "test", "fixtures",
                                              "xsec_O16_numu_CC.xml"),
                           generatorlist = "CCQE", runnumber = 7)
    @test NuGENIE.checkconfig(genie, cfg) === cfg

    workdir = mktempdir(mkpath(joinpath(pkgdir(NuGENIE), "output")))
    NuGENIE.writeinputs(cfg, workdir)
    log = NuGENIE.run!(container, Cmd(cfg); workdir, log = "gevgen.log")
    @test occursin("Will generate 5 events", read(log, String))
    @test isfile(joinpath(workdir, "gntp.7.ghep.root"))
end
