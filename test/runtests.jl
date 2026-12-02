using NuGENIE
using Test

@testset "NuGENIE.jl" begin
    @test NuGENIE isa Module

    # One file per topic as the package grows
    # include("test_pdg.jl")
end
