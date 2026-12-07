using NuGENIE
using Test

@testset "Spline sets and totals" begin
    set = SplineSet(joinpath(@__DIR__, "fixtures", "xsec_O16_numu_CC.xml"))

    @testset "Lookup" begin
        @test length(set) == 46
        @test set.tune == "G18_02a_00_000"
        name = "nu:14;tgt:1000080160;N:2112;proc:Weak[CC],QES;"
        key = parse(InteractionKey, name)
        @test haskey(set, key)
        @test set[key] isa XSecSpline
        @test set[name] === set[key]                # by string or by key: the same spline
        nc = "nu:14;tgt:1000080160;N:2112;proc:Weak[NC],QES;"
        @test !haskey(set, parse(InteractionKey, nc))
        @test_throws KeyError set[nc]
        @test all(k -> k.probe == 14, keys(set))
    end

    @testset "Totals for one nucleus" begin
        E = 1.0
        cc = totalxsec(set, :numu, :O16; current = :CC)
        @test length(cc.splines) == 46
        @test cc(E) ≈ sum(spl(E) for spl in values(set.splines))
        parts = [totalxsec(set, :numu, :O16; process = p) for p in (:QES, :MEC, :RES, :DIS, :COH)]
        @test sum(σ(E) for σ in parts) ≈ cc(E)
        @test totalxsec(set, 14, 1000080160)(E) ≈ cc(E)       # PDG codes work too
        @test 0.5 < to_1e38cm2(cc(E)) / 16 < 1.5             # ~1e-38 cm² per nucleon at 1 GeV
        @test cc(20.0) == 0                                   # above the last knot
        @test_throws ArgumentError totalxsec(set, :numubar, :O16)
        @test_throws ArgumentError totalxsec(set, :numu, :O16; current = :NC)
    end

    @testset "Totals for a target mix" begin
        E = 1.0
        @test totalxsec(set, :numu, TargetMix(:O16))(E) ≈ totalxsec(set, :numu, :O16)(E) / 16
        @test_throws ArgumentError totalxsec(set, :numu, WATER)   # no hydrogen splines here
        # A made-up set: constant cross sections, 1 on hydrogen and 32 on oxygen
        flat(σ) = XSecSpline([0.1, 10.0], [σ, σ])
        h = parse(InteractionKey, "nu:14;tgt:1000010010;N:2212;proc:Weak[NC],QES;")
        o = parse(InteractionKey, "nu:14;tgt:1000080160;N:2112;proc:Weak[NC],QES;")
        made_up = SplineSet("test", Dict(h => flat(1.0), o => flat(32.0)))
        mix = TargetMix(:H1 => 0.5, :O16 => 0.5)                  # half the mass each
        @test totalxsec(made_up, :numu, mix)(E) ≈ 0.5 * 1.0 / 1 + 0.5 * 32.0 / 16
    end

    @testset "Duplicate splines" begin
        f = readsplinexml(joinpath(@__DIR__, "fixtures", "xsec_O16_CCQE_tiny.xml"))
        twice = SplineFile(f.path, f.version, f.tune, f.uselog, [f.splines; f.splines])
        @test_throws ArgumentError SplineSet(twice)
    end
end
