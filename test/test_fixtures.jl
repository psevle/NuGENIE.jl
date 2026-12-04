using Test

@testset "Fixtures" begin
    dir = joinpath(@__DIR__, "fixtures")
    for name in ("xsec_O16_CCQE_tiny.xml", "xsec_O16_numu_CC.xml",
                 "numu_O16_CC.ghep.root", "numu_O16_CC.gst.root", "numu_O16_CC.gtrac.root")
        path = joinpath(dir, name)
        @test isfile(path)
        @test filesize(path) < 1_000_000    # keep fixtures small
    end
end

