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
    cfg = SplineConfig(probes = :numu, targets = :H1, tune = "G18_02a_00_000", emax = 10,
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

# A backend that stands in for gmkspl: "computes" one spline for the probe and target it's
# asked for, none for targets in `none`, and fails for targets in `broken`
struct StandInGmkspl <: NuGENIE.AbstractBackend
    none::Vector{String}
    broken::Vector{String}
    asked::Vector{String}       # the probes and targets asked for
    given::Vector{String}       # those that came with input splines
end
StandInGmkspl(; none = [], broken = []) = StandInGmkspl(none, broken, [], [])

function NuGENIE.command(backend::StandInGmkspl, cmd::Cmd; workdir = nothing)
    probe, target = cmd.exec[3], cmd.exec[5]
    push!(backend.asked, "$probe $target")
    "--input-cross-sections" in cmd.exec && push!(backend.given, "$probe $target")
    target in backend.broken && return Cmd(`sh -c 'echo no luck; exit 1'`; dir = workdir)
    spline = """
          <genie_tune name="G18_02a_00_000">
            <spline name="genie::Model/Default/nu:$probe;tgt:$target;N:2112;proc:Weak[CC],QES;" nknots="2">
              <knot> <E> 0.01 </E> <xsec> 0.0 </xsec> </knot>
              <knot> <E> 10.0 </E> <xsec> 1.0e-10 </xsec> </knot>
            </spline>
          </genie_tune>
        """
    write(joinpath(workdir, "xsec_splines.xml"),
          "<genie_xsec_spline_list version=\"3.00\" uselog=\"1\">\n",
          target in backend.none ? "" : spline, "</genie_xsec_spline_list>\n")
    return Cmd(`true`; dir = workdir)
end

@testset "Many probes and targets" begin
    install(backend) = GENIEInstall(backend, "/opt/genie", v"3.8.0", v"6.34.0", String[],
                                    [Tune("G18_02a_00_000")], ["CCQE"])
    config(probes, targets) = SplineConfig(; probes, targets, tune = "G18_02a_00_000",
                                           emax = 10, seed = 1, generatorlist = "CCQE")
    # What a spline file has, as (probe, target) pairs
    pairs(path) = sort(unique((s.key.probe, s.key.target) for s in readsplinexml(path).splines))
    O16, Ar40, H1, n = 1000080160, 1000180400, 1000010010, 1000000010
    quiet(f) = Base.CoreLogging.with_logger(f, Base.CoreLogging.NullLogger())

    @testset "One gmkspl each, then merged" begin
        dir = mktempdir()
        backend = StandInGmkspl()
        genie = install(backend)
        cfg = config([:numu, :numubar], [:O16, :Ar40])
        path = quiet(() -> getsplines(genie, cfg; dir, jobs = 2))
        @test pairs(path) == [(-14, O16), (-14, Ar40), (14, O16), (14, Ar40)]
        @test length(readsplinexml(path).splines) == 4

        # Free nucleons first, then the nuclei, which are given their splines
        nuclei = ["-14 $O16", "-14 $Ar40", "14 $O16", "14 $Ar40"]
        @test sort(backend.asked[1:4]) == ["-14 $n", "-14 $H1", "14 $n", "14 $H1"]
        @test sort(backend.asked[5:end]) == nuclei
        @test sort(backend.given) == nuclei

        # Parts are used again, and so are the free nucleons
        quiet(() -> getsplines(genie, config(:numu, :Ar40); dir))
        @test length(backend.asked) == 8
        quiet(() -> getsplines(genie, config(:numu, [:O16, :Ar40, :C12]); dir))
        @test backend.asked[9:end] == ["14 1000060120"]
        @test !any(startswith("running_"), readdir(dir))
        @test_throws ArgumentError getsplines(genie, config(:nue, :O16); dir, jobs = 0)
    end

    @testset "Continuing after a failure" begin
        dir = mktempdir()
        backend = StandInGmkspl(broken = [string(O16)])
        cfg = config(:numu, [:O16, :Ar40])
        @test_throws GENIEError quiet(() -> getsplines(install(backend), cfg; dir))
        @test last(backend.asked) == "14 $Ar40"           # argon was done all the same

        empty!(backend.broken)
        empty!(backend.asked)
        path = quiet(() -> getsplines(install(backend), cfg; dir))
        @test pairs(path) == [(14, O16), (14, Ar40)]
        @test backend.asked == ["14 $O16"]
    end

    @testset "Nothing to compute" begin
        dir = mktempdir()
        genie = install(StandInGmkspl(none = [string(H1)]))
        path = quiet(() -> getsplines(genie, config(:numu, WATER); dir))
        @test pairs(path) == [(14, O16)]
        @test_throws ArgumentError quiet(() -> getsplines(genie, config(:numu, :H1); dir))

        # No free-nucleon splines at all, as for MEC: the nucleus goes without
        backend = StandInGmkspl(none = [string(n), string(H1)])
        path = quiet(() -> getsplines(install(backend), config(:nue, :O16); dir))
        @test pairs(path) == [(12, O16)]
        @test isempty(backend.given)
    end
end

@testset "Merging spline files" begin
    fixture(name) = joinpath(pkgdir(NuGENIE), "test", "fixtures", name)
    small, big = fixture("xsec_O16_CCQE_tiny.xml"), fixture("xsec_O16_numu_CC.xml")
    names(path) = [(s.algorithm, s.key) for s in readsplinexml(path).splines]
    output = joinpath(mktempdir(), "merged.xml")

    # A spline in both is taken from the first; values are copied as they are
    @test NuGENIE.mergesplines([small, big], output) == output
    @test names(output) == union(names(small), names(big))
    @test readsplinexml(output).tune == "G18_02a_00_000"
    merged, original = readsplinexml(output).splines, readsplinexml(small).splines
    @test all(merged[i].xsecs == original[i].xsecs for i in eachindex(original))

    other = joinpath(mktempdir(), "other.xml")
    write(other, replace(read(small, String), "G18_02a_00_000" => "G18_10a_02_11b"))
    @test_throws ArgumentError NuGENIE.mergesplines([small, other], output)
end
