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

# Splines, events and a summary tree, each from its config, in one work folder
@testset "From splines to events" begin
    container = ContainerBackend("nugenie/genie:3.08.00")
    workdir = mktempdir(mkpath(joinpath(pkgdir(NuGENIE), "output")))

    # ν_μ CCQE on ¹⁶O up to 2 GeV: about a minute
    splines = SplineConfig(probes = :numu, targets = :O16, tune = "G18_02a_00_000",
                           emax = 2, nknots = 5, generatorlist = "CCQE", seed = 1,
                           output = "xsec.xml")
    xsec = NuGENIE.run!(container, splines; workdir)
    @test xsec == joinpath(workdir, "xsec.xml")
    file = readsplinexml(xsec)
    @test file.tune == "G18_02a_00_000"
    @test all(s -> last(s.energies) == 2.0, file.splines)

    gen = GenerationConfig(probe = :numu, target = :O16, flux = Mono(1),
                           tune = "G18_02a_00_000", splines = xsec, nevents = 5, seed = 1,
                           generatorlist = "CCQE", runnumber = 3)
    @test NuGENIE.run!(container, gen; workdir) == joinpath(workdir, "gntp.3.ghep.root")

    gst = NuGENIE.run!(container, ConvertConfig(gen); workdir)
    @test count(GSTFile(gst).qel) == 5     # 5 events, all quasi-elastic
end
