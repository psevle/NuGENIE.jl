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
    include("test_flux.jl")
    include("test_splinekeys.jl")
    include("test_splinexml.jl")
    include("test_interpolation.jl")
    include("test_splineset.jl")
    include("test_genie_reference.jl")
    include("test_gst.jl")
    include("test_rootracker.jl")
    include("test_events.jl")
    include("test_backends.jl")
    include("test_locate.jl")
    include("test_env.jl")
    include("test_execute.jl")
    include("test_config.jl")
    include("test_cache.jl")
    include("test_generate.jl")
    include("test_jobs.jl")
    include("test_provenance.jl")

    # Tests that run GENIE in its container (nugenie/genie:3.08.00). Opt in with
    #   NUGENIE_INTEGRATION=1 julia --project -e 'using Pkg; Pkg.test()'
    if get(ENV, "NUGENIE_INTEGRATION", "") == "1"
        include("integration/test_locate.jl")
        include("integration/test_env.jl")
        include("integration/test_execute.jl")
        include("integration/test_flux.jl")
        include("integration/test_config.jl")
        include("integration/test_generate.jl")
        include("integration/test_jobs.jl")
    end
end
