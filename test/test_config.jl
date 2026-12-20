@testset "Generation configs" begin
    # ν_μ on ¹⁶O, tune G18_02a_00_000, 0.01 to 10 GeV
    xsec = joinpath(pkgdir(NuGENIE), "test", "fixtures", "xsec_O16_numu_CC.xml")
    # A good config's keywords, and a config with some of them changed
    good = (probe = :numu, target = :O16, flux = FormulaFlux("x*exp(-x)", 0.5, 10),
            tune = "G18_02a_00_000", splines = xsec, nevents = 100, seed = 42)
    config(; changes...) = GenerationConfig(; good..., changes...)
    cfg = config()

    @testset "Built" begin
        @test cfg.probe == 14
        @test cfg.target == TargetMix(:O16)
        @test cfg.tune == Tune("G18_02a_00_000")
        @test cfg.splines == xsec
        @test (cfg.generatorlist, cfg.runnumber) == ("Default", 0)
        @test config(target = Nucleus(8, 16)).target == TargetMix(:O16)
        @test config(seed = typemax(UInt32)).seed == 4294967295
        @test config(flux = Mono(10)).flux == Mono(10)
    end

    @testset "Checked" begin
        @test_throws UndefKeywordError GenerationConfig(probe = :numu, target = :O16,
            flux = Mono(1), tune = "G18_02a_00_000", splines = xsec, nevents = 100)
        for seed in (0, -1, 2^32)
            @test_throws ArgumentError config(; seed)
        end
        @test_throws ArgumentError config(probe = :C12)       # not a neutrino
        @test_throws ArgumentError config(nevents = 0)
        @test_throws ArgumentError config(runnumber = -1)
        @test_throws ArgumentError config(generatorlist = "")
        @test_throws ArgumentError config(tune = "G18_02a")   # not a tune name

        # The spline file: its tune, probe, targets and energies
        @test_throws ArgumentError config(splines = joinpath(mktempdir(), "missing.xml"))
        @test_throws ArgumentError config(tune = "G18_10a_02_11b")
        @test_throws ArgumentError config(probe = :numubar)
        @test_throws ArgumentError config(target = WATER)     # no splines for ¹H
        @test_throws ArgumentError config(flux = Mono(20))
        @test_throws ArgumentError config(flux = FormulaFlux("x", 0.5, 20))
    end

    @testset "The command" begin
        @test Cmd(cfg).exec == ["gevgen", "-n", "100", "-p", "14", "-t", "1000080160",
                                "-e", "0.5,10.0", "-f", "x*exp(-x)",
                                "--tune", "G18_02a_00_000",
                                "--cross-sections", "xsec_O16_numu_CC.xml",
                                "--event-generator-list", "Default", "--seed", "42", "-r", "0"]
        # Shown quoted, as for a shell
        @test occursin("-f 'x*exp(-x)' --tune", repr(MIME"text/plain"(), cfg))

        # Its input files, in the work folder
        dir = mktempdir()
        @test NuGENIE.writeinputs(config(flux = HistFlux([0.5, 1, 2], [2, 1])), dir) == dir
        @test isfile(joinpath(dir, "xsec_O16_numu_CC.xml"))
        @test isfile(joinpath(dir, "flux.txt"))
    end

    @testset "Against an install" begin
        # A made-up install: checkconfig only looks at its tunes and generator lists
        install = GENIEInstall(LocalBackend(), "/opt/genie", v"3.8.0", v"6.34.0", String[],
                               [Tune("G18_02a_00_000")], ["Default", "CCQE"])
        @test NuGENIE.checkconfig(install, cfg) === cfg
        @test NuGENIE.checkconfig(install, config(generatorlist = "CCQE")) isa GenerationConfig
        @test_throws ArgumentError NuGENIE.checkconfig(install, config(generatorlist = "CCDIS"))
        notune = GENIEInstall(LocalBackend(), "/opt/genie", v"3.8.0", v"6.34.0", String[],
                              Tune[], ["Default"])
        @test_throws ArgumentError NuGENIE.checkconfig(notune, cfg)
    end
end
