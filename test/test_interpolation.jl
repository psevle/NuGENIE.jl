using NuGENIE
using Test

@testset "Cross-section interpolation" begin
    @testset "Reproduces polynomials" begin
        # A not-a-knot spline reproduces any cubic exactly. A "natural" spline,
        # with zero curvature at the ends, would not: this pins down the end conditions.
        cubic(E) = 1 + E + 0.5E^2 + 0.1E^3
        knots = [1.0, 1.3, 2.0, 2.2, 3.1, 4.0, 5.0]       # deliberately uneven
        σ = XSecSpline(knots, cubic.(knots))
        for E in range(1, 5, length = 17)
            @test σ(E) ≈ cubic(E) rtol = 1e-12
        end
        # With 3 knots: the parabola through them. With 2: the straight line.
        parabola(E) = 2 + E^2
        @test XSecSpline([1.0, 2.0, 4.0], parabola.([1.0, 2.0, 4.0]))(3.0) ≈ parabola(3.0)
        @test XSecSpline([1.0, 3.0], [2.0, 6.0])(2.5) ≈ 5.0
        @test XSecSpline([1, 2, 3], [1, 4, 9])(2) ≈ 4        # integers work too
    end

    @testset "Zero knots and the knot range" begin
        σ = XSecSpline([1.0, 2.0, 3.0, 4.0, 5.0], [0.0, 0.0, 1.0, 2.0, 1.5])
        @test σ(1.5) == 0          # between two zero knots
        @test σ(2.5) == 0.5        # next to a zero knot: straight line
        @test σ(3.0) == 1.0
        @test σ(5.0) ≈ 1.5         # the last knot
        @test σ(0.5) == 0          # below the knots
        @test σ(5.5) == 0          # above the knots
        @test σ(Inf) == 0
        @test_throws DomainError σ(NaN)
        # GENIE counts anything below 0.001 * eps(Float64) as zero
        @test XSecSpline([1.0, 2.0, 3.0], [1e-25, 1e-25, 1.0])(1.5) == 0
    end

    @testset "Same numbers as GENIE" begin
        # Reference: gspl2root -f xsec_O16_CCQE_tiny.xml -p 14 -t 1000080160,
        # graph nu_mu_O16/qel_cc_n, in 10⁻³⁸ cm² (they agree to the last bit)
        r = readsplinexml(joinpath(@__DIR__, "fixtures", "xsec_O16_CCQE_tiny.xml")).splines[2]
        σ = XSecSpline(r.energies, r.xsecs)
        @test to_1e38cm2(σ(3.4579310344827583)) ≈ 6.553107408269437 rtol = 1e-12
        @test to_1e38cm2(σ(6.905862068965517)) ≈ 6.361251473453354 rtol = 1e-12
        @test σ(0.01) == 0                       # first knot is zero (below threshold)
        @test σ(10.353793103448275) == 0         # above the last knot, 10 GeV
        @test all(σ.(r.energies[2:end]) .≈ r.xsecs[2:end])   # passes through the knots
    end

    @testset "Invalid input" begin
        @test_throws ArgumentError XSecSpline([1.0], [1.0])                 # one knot
        @test_throws ArgumentError XSecSpline([1.0, 2.0], [1.0])            # lengths differ
        @test_throws ArgumentError XSecSpline([2.0, 1.0], [1.0, 1.0])       # decreasing
        # The spline keeps its own copy of the knots
        values = [1.0, 2.0, 3.0]
        σ = XSecSpline([1.0, 2.0, 3.0], values)
        values[2] = 100.0
        @test σ(2.0) ≈ 2.0
    end
end
