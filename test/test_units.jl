using NuGENIE
using NuGENIE: Units
using Test

@testset "Units" begin
    @testset "Constants" begin
        @test Units.GeV == 1
        @test Units.MeV == 1e-3
        @test Units.cm == 0.01 * Units.m
        @test Units.cm2 == Units.cm^2
        @test Units.fm ≈ 1 / 0.1973269804 rtol = 1e-12          # 1 fm = 5.068 GeV⁻¹
        @test 1 / Units.cm2 ≈ (1.973269804e-14)^2 rtol = 1e-12  # 1 GeV⁻² = (ħc in GeV·cm)² cm²
        @test 1 / Units.mb ≈ 0.3894 atol = 1e-4                  # 1 GeV⁻² = 0.3894 mb
        @test Units.barn / Units.cm2 ≈ 1e-24
    end

    @testset "Cross-section conversion" begin
        @test to_1e38cm2(1e-38 * Units.cm2) ≈ 1
        @test to_1e38cm2(1.0) ≈ 3.8938e10 rtol = 1e-4
        @test to_1e38cm2(1) isa Float64                          # integers work too
        for σ in (0.0, 1e-12, 5.9092015236e-11, 1.7367799557e-10)
            @test from_1e38cm2(to_1e38cm2(σ)) ≈ σ
        end
        # Knot from test/fixtures/xsec_O16_CCQE_tiny.xml: νμ CCQE on ¹⁶O neutrons at
        # 1.05 GeV. GENIE splines are per nucleus: 8 neutrons × ≈0.85e-38 cm².
        @test to_1e38cm2(1.7367799557e-10) ≈ 6.7627 atol = 1e-4
    end
end
