using NuGENIE
using Test

@testset "Spline keys" begin
    @testset "Parsing each kind of key" begin
        qe = parse(InteractionKey, "genie::LwlynSmithQELCCPXSec/Dipole/nu:14;tgt:1000080160;N:2112;proc:Weak[CC],QES;")
        @test qe.probe == 14
        @test qe.target == pdgcode(:O16)
        @test qe.hitnuc == 2112
        @test qe.hitquark == 0
        @test qe.current == :CC
        @test qe.process == :QES
        @test qe.exclusive == ""

        res = parse(InteractionKey, "nu:14;tgt:1000080160;N:2212;proc:Weak[CC],RES;res:12;")
        @test res.process == :RES
        @test res.exclusive == "res:12"

        dis = parse(InteractionKey, "nu:14;tgt:1000080160;N:2112;q:-2(s);proc:Weak[CC],DIS;")
        @test dis.hitquark == -2          # a sea anti-u quark
        @test dis.seaquark
        valence = parse(InteractionKey, "nu:14;tgt:1000080160;N:2112;q:1(v);proc:Weak[CC],DIS;")
        @test valence.hitquark == 1
        @test !valence.seaquark

        mec = parse(InteractionKey, "nu:14;tgt:1000080160;N:2000000200;proc:Weak[CC],MEC;")
        @test mec.hitnuc == 2000000200    # GENIE nucleon-pair pseudo-particle
        @test !isnucleus(mec.hitnuc)

        coh = parse(InteractionKey, "nu:14;tgt:1000080160;proc:Weak[CC],COH;hmult:(p=0,n=0,pi+=1,pi-=0,pi0=0,gamma=0,rho+=0,rho-=0,rho0=0);")
        @test coh.hitnuc == 0             # coherent: no hit nucleon
        @test coh.process == :COH
        @test startswith(coh.exclusive, "hmult:(p=0")

        anti = parse(InteractionKey, "nu:-14;tgt:1000080160;N:2212;proc:Weak[CC],QES;")
        @test anti.probe == -14
        nc = parse(InteractionKey, "nu:12;tgt:1000180400;N:2112;proc:Weak[NC],RES;res:0;")
        @test nc.current == :NC
    end

    @testset "Every key in the fixture files" begin
        for file in ("xsec_O16_CCQE_tiny.xml", "xsec_O16_numu_CC.xml")
            xml = read(joinpath(@__DIR__, "fixtures", file), String)
            for m in eachmatch(r"<spline name=\"([^\"]+)\"", xml)
                name = m[1]
                interaction = split(name, '/')[end]
                key = parse(InteractionKey, name)
                @test interactionstring(key) == interaction    # nothing lost
                @test key.target == pdgcode(:O16)
            end
        end
    end

    @testset "Keys as Dict keys" begin
        a = parse(InteractionKey, "nu:14;tgt:1000080160;N:2112;proc:Weak[CC],QES;")
        b = parse(InteractionKey, "genie::Other/Config/nu:14;tgt:1000080160;N:2112;proc:Weak[CC],QES;")
        @test a == b                       # the algorithm is not part of the key
        @test hash(a) == hash(b)
        @test Dict(a => 1.0)[b] == 1.0
        @test a != parse(InteractionKey, "nu:14;tgt:1000080160;N:2212;proc:Weak[CC],QES;")
    end

    @testset "Invalid input" begin
        @test_throws ArgumentError parse(InteractionKey, "dm;tgt:1000080160;N:2112;proc:DarkMatter,DMEL;")
        @test_throws ArgumentError parse(InteractionKey, "nu:14;tgt:1000080160;N:2112;proc:DarkMatter,QES;")
        @test_throws ArgumentError parse(InteractionKey, "nu:14;tgt:1000080160;N:2112;proc:Weak[CC],XYZ;")
        @test_throws ArgumentError parse(InteractionKey, "nu:14;tgt:1000080160;N:2112;")   # no proc
        @test_throws ArgumentError parse(InteractionKey, "nu:abc;tgt:1000080160;proc:Weak[CC],QES;")
        @test_throws ArgumentError parse(InteractionKey, "genie::Alg/Config")
        @test_throws ArgumentError InteractionKey(14, 1000080160, 2112, 0, false, :XX, :QES, "")
        @test_throws ArgumentError InteractionKey(14, 1000080160, 2112, 0, false, :CC, :QE, "")
    end
end

