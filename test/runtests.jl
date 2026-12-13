using NuGENIE
using Test
using Aqua

@testset "NuGENIE.jl" begin
    @testset "Code quality (Aqua.jl)" begin
        Aqua.test_all(NuGENIE)
    end

    @test NuGENIE isa Module

    # One file per topic as the package grows
    include("test_fixtures.jl")
    include("test_pdg.jl")
    include("test_targets.jl")
    include("test_units.jl")
    include("test_tunes.jl")
    include("test_splinekeys.jl")
    include("test_splinexml.jl")
    include("test_interpolation.jl")
    include("test_splineset.jl")
    include("test_genie_reference.jl")
    include("test_gst.jl")
    include("test_rootracker.jl")
    include("test_events.jl")
    include("test_backends.jl")
end
