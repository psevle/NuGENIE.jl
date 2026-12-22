@testset "Spline cache" begin
    xsec = joinpath(pkgdir(NuGENIE), "test", "fixtures", "xsec_O16_numu_CC.xml")
    good = (probes = :numu, targets = :O16, tune = "G18_02a_00_000", emax = 10, seed = 1,
            generatorlist = "CC")
    config(; changes...) = SplineConfig(; good..., changes...)
    cfg = config()
    version = v"3.8.0"
    key = NuGENIE.cachekey(cfg, version)

    @testset "Keys" begin
        # Written out: if this changes, everybody's cached splines are lost
        @test key == "0425e14eeb980b65c1e545b3556cd00d06cc510db16b2557fdd344ae8cdbaed8"

        # The same splines, asked for in another way
        @test NuGENIE.cachekey(config(probes = [14, 14], emax = 10.0), version) == key
        @test NuGENIE.cachekey(config(output = "other.xml"), version) == key

        # Other splines
        others = [config(probes = [:numu, :numubar]), config(targets = :Ar40),
                  config(tune = "G18_10a_02_11b"), config(emax = 20),
                  config(nknots = 50), config(seed = 2), config(generatorlist = "CCQE"),
                  config(inputsplines = xsec)]
        keys = [NuGENIE.cachekey.(others, version); NuGENIE.cachekey(cfg, v"3.6.2")]
        @test allunique([key; keys])
    end

    @testset "Storing and finding" begin
        dir = joinpath(mktempdir(), "cache")     # made when needed
        @test NuGENIE.findsplines(cfg, version; dir) === nothing
        path = NuGENIE.storesplines(xsec, cfg, version; dir)
        @test path == joinpath(dir, key, "splines.xml")
        @test read(path) == read(xsec)
        @test NuGENIE.findsplines(cfg, version; dir) == path
        @test NuGENIE.findsplines(config(emax = 20), version; dir) === nothing
        @test readdir(dir) == [key]              # nothing temporary left behind

        manifest = NuGENIE.TOML.parsefile(joinpath(dir, key, "manifest.toml"))
        @test manifest["tune"] == "G18_02a_00_000"
        @test manifest["targets"] == "1000080160"
        @test manifest["seed"] == "1"

        # A damaged file isn't used, and storing again repairs it
        write(path, "damaged")
        @test (@test_logs (:warn,) NuGENIE.findsplines(cfg, version; dir)) === nothing
        NuGENIE.storesplines(xsec, cfg, version; dir)
        @test NuGENIE.findsplines(cfg, version; dir) == path

        # Nor is one without its manifest
        rm(joinpath(dir, key, "manifest.toml"))
        @test (@test_logs (:warn,) NuGENIE.findsplines(cfg, version; dir)) === nothing
    end

    @testset "Refused" begin
        dir = mktempdir()
        @test_throws ArgumentError NuGENIE.storesplines(xsec, config(tune = "G18_10a_02_11b"),
                                                        version; dir)
        empty = joinpath(mktempdir(), "empty.xml")
        write(empty, """
              <genie_xsec_spline_list version="3.00" uselog="1">
                <genie_tune name="G18_02a_00_000"></genie_tune>
              </genie_xsec_spline_list>
              """)
        @test_throws ArgumentError NuGENIE.storesplines(empty, cfg, version; dir)
        @test isempty(readdir(dir))
    end

    @test isdir(NuGENIE.cachedir())
end
