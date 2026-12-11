using DataFrames
import Tables

@testset "gst reader" begin
    fixtures = joinpath(@__DIR__, "fixtures")
    path = joinpath(fixtures, "numu_O16_CC.gst.root")
    gst = GSTFile(path)

    @testset "Opening" begin
        @test length(gst) == 1000
        @test length(propertynames(gst)) == 99
        @test propertynames(gst)[1:4] == [:iev, :neu, :fspl, :tgt]    # file order
        @test repr(gst) == "GSTFile(\"numu_O16_CC.gst.root\", 1000 events, 99 branches)"
        @test_throws ArgumentError GSTFile(joinpath(fixtures, "numu_O16_CC.gtrac.root"))
    end

    @testset "Branches" begin
        @test all(==(14), gst.neu)            # ν_μ
        @test all(==(13), gst.fspl)           # μ⁻
        @test all(==(1000080160), gst.tgt)    # ¹⁶O
        @test all(gst.cc) && !any(gst.nc)
        # The process mix in fixtures/README.md
        @test count(gst.qel) == 241
        @test count(gst.res) == 350
        @test count(gst.dis) == 340
        @test count(gst.mec) == 60
        @test count(gst.coh) == 9
    end

    @testset "Final-state arrays" begin
        @test length.(gst.pdgf) == gst.nf
        @test length.(gst.Ef) == gst.nf
        @test length.(gst.pzf) == gst.nf
        # The counts agree with the particles listed
        @test count.(pdg -> abs(pdg) == 2212, gst.pdgf) == gst.nfp
        @test count.(pdg -> abs(pdg) == 2112, gst.pdgf) == gst.nfn
        @test count.(==(211), gst.pdgf) == gst.nfpip
        @test count.(==(-211), gst.pdgf) == gst.nfpim
        @test count.(==(111), gst.pdgf) == gst.nfpi0
    end

    @testset "Events" begin
        ev = gst[1]
        @test ev.Ev == gst.Ev[1]
        @test ev.pdgf == [2112, 211]
        @test count(ev -> ev.qel, gst) == 241    # a loop over the events
    end

    @testset "Selected branches" begin
        some = GSTFile(path; branches = ["El", "Ev", r"^nf"])
        @test length(some) == 1000
        @test propertynames(some)[1:3] == [:Ev, :El, :nfp]    # file order again
        @test length(propertynames(some)) == 2 + 11
        @test some.El == gst.El
    end

    @testset "Tables.jl" begin
        @test Tables.istable(gst)
        df = DataFrame(gst)
        @test size(df) == (1000, 99)
        @test names(df)[1:4] == ["iev", "neu", "fspl", "tgt"]
        @test df.Ev == gst.Ev
        @test count(df.qel) == 241
    end

    @testset "XSec agrees with the splines" begin
        # For QE and MEC events the spline follows from the hit nucleon (or pair);
        # gst's XSec is that spline at Ev, in 10⁻³⁸ cm².
        set = SplineSet(joinpath(fixtures, "xsec_O16_numu_CC.xml"))
        xsec, expected = Float64[], Float64[]
        for ev in gst
            if ev.qel && !ev.charm
                process = "QES"
            elseif ev.mec
                process = "MEC"
            else
                continue
            end
            σ = set["nu:14;tgt:1000080160;N:$(ev.hitnuc);proc:Weak[CC],$process;"]
            push!(xsec, ev.XSec)
            push!(expected, to_1e38cm2(σ(ev.Ev)))
        end
        @test length(xsec) == 238 + 60
        @test xsec ≈ expected rtol = 1e-14
    end
end
