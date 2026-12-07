using NuGENIE
using Test

# Reference values computed by GENIE itself (made by test/fixtures/make_references.sh):
#   xsec_O16_numu_CC_genie.txt  genie::Spline::Evaluate for every spline, at the knots,
#                               halfway between them, and below and above them
#   xsec_O16_numu_CC_totcc.txt  the tot_cc graph of gspl2root, in 10⁻³⁸ cm²

# Parse one "E σ" line and append the two numbers
function push_point!(E, σ, line)
    e, s = split(line)
    push!(E, parse(Float64, e))
    push!(σ, parse(Float64, s))
end

# xsec_O16_numu_CC_genie.txt: a "spline <name>" line, then that spline's "E σ" lines
function read_genie_reference(path)
    reference = Dict{String,Tuple{Vector{Float64},Vector{Float64}}}()
    E, σ = Float64[], Float64[]
    for line in eachline(path)
        if startswith(line, "spline ")
            E, σ = Float64[], Float64[]          # new vectors for each spline
            reference[chopprefix(line, "spline ")] = (E, σ)
        else
            push_point!(E, σ, line)
        end
    end
    return reference
end

@testset "Same numbers as GENIE" begin
    fixtures = joinpath(@__DIR__, "fixtures")
    set = SplineSet(joinpath(fixtures, "xsec_O16_numu_CC.xml"))

    @testset "Every spline (genie::Spline::Evaluate)" begin
        reference = read_genie_reference(joinpath(fixtures, "xsec_O16_numu_CC_genie.txt"))
        @test length(reference) == length(set) == 46
        for (name, (E, σ_genie)) in reference
            @test set[name].(E) == σ_genie       # identical, to the last bit
        end
    end

    @testset "Total CC cross section (gspl2root tot_cc)" begin
        E, σ_genie = Float64[], Float64[]
        for line in eachline(joinpath(fixtures, "xsec_O16_numu_CC_totcc.txt"))
            push_point!(E, σ_genie, line)
        end
        σ = totalxsec(set, :numu, :O16; current = :CC)
        @test length(E) == 100
        # GENIE adds the 46 splines up in another order, so allow for rounding
        @test to_1e38cm2.(σ.(E)) ≈ σ_genie rtol = 1e-14
    end
end
