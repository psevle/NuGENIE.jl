using NuGENIE
using Test

@testset "Spline XML reader" begin
    fixtures = joinpath(@__DIR__, "fixtures")

    @testset "Tiny CCQE file" begin
        f = readsplinexml(joinpath(fixtures, "xsec_O16_CCQE_tiny.xml"))
        @test f.version == "3.00"
        @test f.tune == "G18_02a_00_000"
        @test f.uselog
        @test length(f.splines) == 2

        antinu, nu = f.splines                       # file order: ν̄μ first
        @test antinu.key.probe == -14
        @test antinu.key.hitnuc == 2212
        @test nu.key == parse(InteractionKey, "nu:14;tgt:1000080160;N:2112;proc:Weak[CC],QES;")
        @test nu.algorithm == "genie::LwlynSmithQELCCPXSec/Dipole"

        for r in f.splines
            @test length(r.energies) == length(r.xsecs) == 30   # gmkspl -n 20 gives 30 knots
            @test first(r.energies) == 0.01
            @test last(r.energies) == 10.0                      # gmkspl -e 10
            @test all(diff(r.energies) .> 0)
            @test all(>=(0), r.xsecs)
        end
        @test antinu.xsecs[1] == 0                   # below threshold
        # The knot checked by hand in M0.3: 1.05 GeV, 6.76e-38 cm² per ¹⁶O nucleus
        i = findfirst(==(1.04956), nu.energies)
        @test i !== nothing
        @test nu.xsecs[i] == 1.7367799557e-10
        @test to_1e38cm2(nu.xsecs[i]) ≈ 6.7627 atol = 1e-4
        @test nu.energies !== antinu.energies        # each spline has its own arrays
    end

    @testset "All νμ CC splines" begin
        f = readsplinexml(joinpath(fixtures, "xsec_O16_numu_CC.xml"))
        @test length(f.splines) == 46
        @test all(r -> length(r.energies) == 30, f.splines)
        @test all(r -> r.key.target == pdgcode(:O16) && r.key.current == :CC, f.splines)
        counts = Dict{Symbol,Int}()
        for r in f.splines
            counts[r.key.process] = get(counts, r.key.process, 0) + 1
        end
        @test counts == Dict(:QES => 4, :RES => 25, :DIS => 14, :MEC => 2, :COH => 1)
        @test allunique(r.key for r in f.splines)     # one spline per interaction
    end

    @testset "Gzipped file" begin
        if Sys.which("gzip") === nothing
            @test_skip "gzip not available"
        else
            mktempdir() do dir
                gz = joinpath(dir, "tiny.xml.gz")
                run(pipeline(`gzip -c $(joinpath(fixtures, "xsec_O16_CCQE_tiny.xml"))`; stdout = gz))
                plain = readsplinexml(joinpath(fixtures, "xsec_O16_CCQE_tiny.xml"))
                zipped = readsplinexml(gz)
                @test length(zipped.splines) == 2
                @test zipped.splines[2].xsecs == plain.splines[2].xsecs
            end
        end
    end

    @testset "Invalid files" begin
        @test_throws ArgumentError readsplinexml(joinpath(fixtures, "no_such_file.xml"))
        mktempdir() do dir
            # One knot fewer than nknots says
            short = joinpath(dir, "short.xml")
            write(short, """
                <genie_xsec_spline_list version="3.00" uselog="1">
                  <spline name="genie::A/B/nu:14;tgt:1000080160;N:2112;proc:Weak[CC],QES;" nknots="2">
                    <knot> <E> 1.0 </E> <xsec> 1e-10 </xsec> </knot>
                  </spline>
                </genie_xsec_spline_list>
                """)
            @test_throws ArgumentError readsplinexml(short)
            # Energies going down
            unsorted = joinpath(dir, "unsorted.xml")
            write(unsorted, """
                <genie_xsec_spline_list version="3.00" uselog="1">
                  <spline name="genie::A/B/nu:14;tgt:1000080160;N:2112;proc:Weak[CC],QES;" nknots="2">
                    <knot> <E> 2.0 </E> <xsec> 1e-10 </xsec> </knot>
                    <knot> <E> 1.0 </E> <xsec> 2e-10 </xsec> </knot>
                  </spline>
                </genie_xsec_spline_list>
                """)
            @test_throws ArgumentError readsplinexml(unsorted)
        end
    end
end
