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
        @test_throws ArgumentError config(target = :Ar40)
        @test_throws ArgumentError config(target = :H1)
        # In a mix, a nucleon without splines may have no interactions: only a warning
        @test (@test_logs (:warn,) config(target = WATER)).target == WATER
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

@testset "Spline and convert configs" begin
    xsec = joinpath(pkgdir(NuGENIE), "test", "fixtures", "xsec_O16_numu_CC.xml")
    install = GENIEInstall(LocalBackend(), "/opt/genie", v"3.8.0", v"6.34.0", String[],
                           [Tune("G18_02a_00_000")], ["Default", "CCQE"])

    @testset "SplineConfig" begin
        good = (probes = [:numu, :numubar], targets = [:O16, :H1], tune = "G18_02a_00_000",
                emax = 10, seed = 1)
        config(; changes...) = SplineConfig(; good..., changes...)
        cfg = config()
        @test cfg.probes == [-14, 14]                        # sorted
        @test cfg.targets == [1000010010, 1000080160]
        @test (cfg.nknots, cfg.generatorlist, cfg.inputsplines) == (nothing, "Default", nothing)
        @test NuGENIE.outputfile(cfg) == "xsec_splines.xml"
        @test config(probes = :numu).probes == [14]          # one probe
        @test config(probes = [14, 14]).probes == [14]       # duplicates dropped
        @test config(targets = WATER).targets == [1000010010, 1000080160]
        @test config(targets = Nucleus(18, 40)).targets == [1000180400]
        @test NuGENIE.checkconfig(install, cfg) === cfg

        @test_throws UndefKeywordError SplineConfig(probes = :numu, targets = :O16,
                                                    tune = "G18_02a_00_000", emax = 10)
        @test_throws ArgumentError config(seed = 0)
        @test_throws ArgumentError config(probes = Symbol[])
        @test_throws ArgumentError config(probes = [14, 11])   # an electron
        @test_throws ArgumentError config(targets = :numu)     # not a nucleus
        @test_throws ArgumentError config(emax = 0)
        @test_throws ArgumentError config(nknots = 0)
        @test_throws ArgumentError config(output = "xsec.txt")
        @test_throws ArgumentError config(output = "splines/xsec.xml")
        @test_throws ArgumentError config(inputsplines = xsec, tune = "G18_10a_02_11b")

        @test Cmd(cfg).exec == ["gmkspl", "-p", "-14,14", "-t", "1000010010,1000080160",
                                "-e", "10.0", "--tune", "G18_02a_00_000",
                                "--event-generator-list", "Default",
                                "--seed", "1", "-o", "xsec_splines.xml"]
        full = config(nknots = 100, inputsplines = xsec, output = "xsec.xml")
        @test Cmd(full).exec == ["gmkspl", "-p", "-14,14", "-t", "1000010010,1000080160",
                                 "-e", "10.0", "-n", "100", "--tune", "G18_02a_00_000",
                                 "--event-generator-list", "Default",
                                 "--input-cross-sections", "xsec_O16_numu_CC.xml", "--no-copy",
                                 "--seed", "1", "-o", "xsec.xml"]
        dir = mktempdir()
        @test NuGENIE.writeinputs(full, dir) == dir
        @test isfile(joinpath(dir, "xsec_O16_numu_CC.xml"))
    end

    @testset "ConvertConfig" begin
        gen = GenerationConfig(probe = :numu, target = :O16, flux = Mono(1),
                               tune = "G18_02a_00_000", splines = xsec, nevents = 5,
                               seed = 1, runnumber = 3)
        @test NuGENIE.outputfile(gen) == "gntp.3.ghep.root"
        cfg = ConvertConfig(gen)
        @test (cfg.events, cfg.format) == ("gntp.3.ghep.root", :gst)
        @test NuGENIE.outputfile(cfg) == "gntp.3.gst.root"
        @test NuGENIE.outputfile(ConvertConfig(gen; format = :rootracker)) == "gntp.3.gtrac.root"
        @test Cmd(cfg).exec == ["gntpc", "-i", "gntp.3.ghep.root", "-f", "gst",
                                "-o", "gntp.3.gst.root"]
        @test NuGENIE.checkconfig(install, cfg) === cfg
        @test_throws ArgumentError ConvertConfig("events.root")
        @test_throws ArgumentError ConvertConfig("out/gntp.3.ghep.root")
        @test_throws ArgumentError ConvertConfig(gen; format = :t2k_rootracker)

        # The event file must be in the work folder already
        dir = mktempdir()
        @test_throws ArgumentError NuGENIE.writeinputs(cfg, dir)
        touch(joinpath(dir, "gntp.3.ghep.root"))
        @test NuGENIE.writeinputs(cfg, dir) == dir
    end

    @testset "Dry runs" begin
        # Only prints the command, quoted as for a shell: nothing runs, nothing is checked
        cfg = ConvertConfig("my events.ghep.root")
        printed = mktemp() do path, io
            redirect_stdout(io) do
                @test NuGENIE.run!(LocalBackend(), cfg; workdir = "nowhere",
                                   dryrun = true) === nothing
            end
            close(io)
            read(path, String)
        end
        @test printed == "gntpc -i 'my events.ghep.root' -f gst -o 'my events.gst.root'\n"
        @test startswith(repr(MIME"text/plain"(), cfg), "ConvertConfig for gntpc:\n  gntpc")
    end
end
