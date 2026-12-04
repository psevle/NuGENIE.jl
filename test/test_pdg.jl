using NuGENIE
using Test

@testset "PDG codes" begin
    @testset "Nucleus to code" begin
        @test pdgcode(Nucleus(6, 12))  == 1000060120
        @test pdgcode(Nucleus(8, 16))  == 1000080160
        @test pdgcode(Nucleus(18, 40)) == 1000180400
        @test pdgcode(Nucleus(1, 1))   == 1000010010    # free proton target
        @test pdgcode(Nucleus(0, 1))   == 1000000010    # free neutron target
        @test pdgcode(Nucleus(1, 3, 1)) == 1010010030   # hypertriton: L = 1
        @test pdgcode(Nucleus(73, 180, 0, 1)) == 1000731801  # Ta180m: isomer I = 1
    end

    @testset "Code to Nucleus" begin
        n = Nucleus(1000180400)
        @test n.Z == 18
        @test n.A == 40
        @test n.L == 0
        @test n.I == 0
        @test Nucleus(1000060120) == Nucleus(6, 12)
        @test Nucleus(Int32(1000080160)) == Nucleus(8, 16)  # any Integer type works
    end

    @testset "Round trips" begin
        for code in (1000010010, 1000000010, 1000060120, 1000080160,
                     1000180400, 1000260560, 1000822080, 1010010030)
            @test pdgcode(Nucleus(code)) == code
        end
        for Z in 0:10:100, A in max(Z, 1):25:300
            n = Nucleus(Z, A)
            @test Nucleus(pdgcode(n)) == n
        end
    end

    @testset "isnucleus" begin
        @test isnucleus(1000080160)
        @test isnucleus(1000000010)       # free neutron
        @test !isnucleus(14)              # neutrino
        @test !isnucleus(2212)            # proton as a particle
        @test !isnucleus(2000000200)      # GENIE pseudo-particle
        @test !isnucleus(-1000080160)     # negative code
        @test !isnucleus(1000080000)      # A = 0
        @test !isnucleus(1000090080)      # Z = 9 > A = 8
        @test !isnucleus(10000080160)     # 11 digits
    end

    @testset "Invalid input" begin
        @test_throws ArgumentError Nucleus(9, 8)        # Z > A
        @test_throws ArgumentError Nucleus(0, 0)        # A = 0
        @test_throws ArgumentError Nucleus(-1, 4)       # negative Z
        @test_throws ArgumentError Nucleus(1, 1000)     # A has 4 digits
        @test_throws ArgumentError Nucleus(1, 2, 10)    # L has 2 digits
        @test_throws ArgumentError Nucleus(1, 2, 0, -1) # negative I
        @test_throws ArgumentError Nucleus(14)          # a neutrino
        @test_throws ArgumentError Nucleus(2000000200)  # pseudo-particle
        @test_throws ArgumentError Nucleus(:numu)       # alias, but not a nucleus
        @test_throws ArgumentError pdgcode(:unobtainium)
    end

    @testset "Aliases" begin
        @test pdgcode(:numu) == 14
        @test pdgcode(:numubar) == -14
        @test pdgcode(:nue) == 12
        @test pdgcode(:nuebar) == -12
        @test pdgcode(:nutau) == 16
        @test pdgcode(:nutaubar) == -16
        @test Nucleus(:H1) == Nucleus(1, 1)
        @test Nucleus(:C12) == Nucleus(6, 12)
        @test Nucleus(:O16) == Nucleus(8, 16)
        @test Nucleus(:Ar40) == Nucleus(18, 40)
        @test Nucleus(Nucleus(8, 16)) == Nucleus(8, 16) # a Nucleus passes through
        @test pdgcode(1000080160) == 1000080160      # integers pass through
    end

    @testset "Codes in the fixture splines" begin
        xml = read(joinpath(@__DIR__, "fixtures", "xsec_O16_numu_CC.xml"), String)
        targets  = [parse(Int, m[1]) for m in eachmatch(r"tgt:(\d+)", xml)]
        hitnucs  = [parse(Int, m[1]) for m in eachmatch(r";N:(\d+)", xml)]
        @test length(targets) == 46
        @test all(==(Nucleus(:O16)), Nucleus.(targets))
        @test !any(isnucleus, hitnucs)    # 2112, 2212 and the MEC pseudo-particles
    end
end
