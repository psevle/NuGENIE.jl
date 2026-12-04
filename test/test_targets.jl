using NuGENIE
using Test

@testset "Target mixtures" begin
    @testset "Construction" begin
        mix = TargetMix(:O16 => 0.888, :H1 => 0.112)
        @test length(mix) == 2
        @test collect(mix) == [Nucleus(1, 1) => 0.112, Nucleus(8, 16) => 0.888]  # sorted by code
        # names, codes and Nucleus values all work, in any order
        @test TargetMix(1000080160 => 0.888, Nucleus(1, 1) => 0.112) == mix
        @test TargetMix(:H1 => 0.112, :O16 => 0.888) == mix
        # a single nucleus
        @test collect(TargetMix(:Ar40)) == [Nucleus(18, 40) => 1.0]
        @test TargetMix(Nucleus(18, 40)) == TargetMix(1000180400) == TargetMix(:Ar40 => 1)
    end

    @testset "Normalising" begin
        ch = TargetMix(:C12 => 12, :H1 => 1; normalize = true)
        @test sum(last, ch) ≈ 1
        @test collect(ch) == [Nucleus(1, 1) => 1 / 13, Nucleus(6, 12) => 12 / 13]
        @test TargetMix(:O16 => 1.0; normalize = true) == TargetMix(:O16)
    end

    @testset "WATER" begin
        weights = Dict(collect(WATER))
        @test weights[Nucleus(:O16)] ≈ 0.8881 atol = 1e-4
        @test weights[Nucleus(:H1)] ≈ 0.1119 atol = 1e-4
        @test sum(last, WATER) ≈ 1
    end

    @testset "GENIE strings" begin
        @test targetstring(TargetMix(:O16 => 0.888, :H1 => 0.112)) ==
              "1000010010[0.112],1000080160[0.888]"
        @test targetstring(TargetMix(:Ar40)) == "1000180400"
        # parse what GENIE accepts, including its own help example
        @test parse(TargetMix, "1000080160[0.95],1000010010[0.05]") ==
              TargetMix(:O16 => 0.95, :H1 => 0.05)
        @test parse(TargetMix, "1000180400") == TargetMix(:Ar40)
        @test parse(TargetMix, " 1000080160[0.5], 1000060120[0.5] ") ==
              TargetMix(:O16 => 0.5, :C12 => 0.5)
        # round trips
        for mix in (WATER, TargetMix(:Ar40), TargetMix(:C12 => 12, :H1 => 1; normalize = true))
            @test parse(TargetMix, targetstring(mix)) == mix
        end
    end

    @testset "Equality, hashing, printing" begin
        a = TargetMix(:O16 => 0.888, :H1 => 0.112)
        b = TargetMix(:H1 => 0.112, :O16 => 0.888)
        @test a == b
        @test hash(a) == hash(b)
        @test length(Set([a, b])) == 1
        @test a != WATER
        @test repr(a) == "TargetMix(1000010010 => 0.112, 1000080160 => 0.888)"
        @test eval(Meta.parse(repr(WATER))) == WATER     # printed form rebuilds the mix
    end

    @testset "Invalid input" begin
        @test_throws ArgumentError TargetMix(:O16 => 0.888, :H1 => 0.1)    # sums to 0.988
        @test_throws ArgumentError TargetMix(:O16 => 1.2, :H1 => -0.2)     # negative weight
        @test_throws ArgumentError TargetMix(:O16 => 1.0, :H1 => 0.0)      # zero weight
        @test_throws ArgumentError TargetMix(:O16 => NaN)
        @test_throws ArgumentError TargetMix(:O16 => Inf; normalize = true)
        @test_throws ArgumentError TargetMix(:O16 => 0.5, :O16 => 0.5)     # repeated nucleus
        @test_throws ArgumentError TargetMix(:O16 => 0.5, 1000080160 => 0.5)
        @test_throws ArgumentError TargetMix()                             # empty
        @test_throws ArgumentError TargetMix(:numu => 1.0)                 # not a nucleus
        @test_throws ArgumentError parse(TargetMix, "1000080160[0.5")      # no closing bracket
        @test_throws ArgumentError parse(TargetMix, "1000080160[abc]")
        @test_throws ArgumentError parse(TargetMix, "O16")
        @test_throws ArgumentError parse(TargetMix, "1000080160[0.5],1000010010")
    end
end
