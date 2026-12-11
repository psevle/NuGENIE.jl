using DataFrames
import Tables

@testset "rootracker reader" begin
    fixtures = joinpath(@__DIR__, "fixtures")
    rt = RooTrackerFile(joinpath(fixtures, "numu_O16_CC.gtrac.root"))
    gst = GSTFile(joinpath(fixtures, "numu_O16_CC.gst.root"))    # the same events

    @testset "Opening" begin
        @test length(rt) == 1000
        @test length(propertynames(rt)) == 19    # every branch but EvtFlags
        @test propertynames(rt)[1:3] == [:EvtCode, :EvtNum, :EvtXSec]    # file order
        @test repr(rt) == "RooTrackerFile(\"numu_O16_CC.gtrac.root\", 1000 events, 19 branches)"
        # GENIE's native file has no gRooTracker tree (and UnROOT can't read its gtree)
        @test_throws ArgumentError RooTrackerFile(joinpath(fixtures, "numu_O16_CC.ghep.root"))
    end

    @testset "EvtCode" begin
        @test eltype(rt.EvtCode) == String
        @test rt.EvtCode[1] == "nu:14;tgt:1000080160;N:2112;q:1(v);proc:Weak[CC],DIS;"
        # The process in EvtCode agrees with gst's flags, event by event
        processes = [parse(InteractionKey, code).process for code in rt.EvtCode]
        @test (processes .== :QES) == gst.qel
        @test (processes .== :RES) == gst.res
        @test (processes .== :DIS) == gst.dis
        @test (processes .== :MEC) == gst.mec
        @test (processes .== :COH) == gst.coh
    end

    @testset "Same events as the gst file" begin
        @test rt.EvtNum == gst.iev
        @test rt.EvtXSec == gst.XSec
        @test rt.EvtDXSec == gst.DXSec
        @test [p4[1][4] for p4 in rt.StdHepP4] == gst.Ev    # particle 1 is the neutrino
        # The final state (status 1) is gst's final state plus the lepton
        @test [count(==(1), status) - 1 for status in rt.StdHepStatus] == gst.nf
    end

    @testset "Particle arrays" begin
        @test length.(rt.StdHepPdg) == rt.StdHepN
        @test length.(rt.StdHepP4) == rt.StdHepN
        @test length.(rt.StdHepFm) == rt.StdHepN
        ev = rt[1]
        @test ev.StdHepPdg[1:2] == [14, 1000080160]    # the neutrino and the nucleus,
        @test ev.StdHepStatus[1:2] == [0, 0]           # the initial state
        @test ev.StdHepPdg[ev.StdHepStatus .== 1] == [13, 2112, 211]
        # Mothers are counted from 0: the μ⁻ (5th particle) comes from the neutrino
        @test ev.StdHepFm[5] == 0
        # and in every event, each particle's mother comes before it
        @test all(all(m < i - 1 for (i, m) in enumerate(fm)) for fm in rt.StdHepFm)
    end

    @testset "Tables.jl" begin
        @test Tables.istable(rt)
        df = DataFrame(rt)
        @test size(df) == (1000, 19)
        @test names(df)[1] == "EvtCode"
        @test df.EvtXSec == rt.EvtXSec
    end

    @testset "EvtXSec agrees with the splines" begin
        # EvtCode names the interaction, so every event can be matched to its spline
        set = SplineSet(joinpath(fixtures, "xsec_O16_numu_CC.xml"))
        expected = [to_1e38cm2(set[ev.EvtCode](ev.StdHepP4[1][4])) for ev in rt]
        @test maximum(abs.(rt.EvtXSec ./ expected .- 1)) < 1e-12
    end
end
