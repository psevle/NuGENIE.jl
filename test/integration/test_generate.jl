@testset "Computing splines into the cache" begin
    genie = GENIEInstall(ContainerBackend("nugenie/genie:3.08.00"))
    # The cache folder must be in the home folder for Colima
    dir = mktempdir(mkpath(joinpath(pkgdir(NuGENIE), "output")))

    # ν̄_μ p → μ⁺ n: a free proton, so there's no nucleus to integrate over
    cfg = SplineConfig(probes = :numubar, targets = :H1, tune = "G18_02a_00_000",
                       emax = 2, seed = 1, generatorlist = "CCQE")
    path = @test_logs (:info,) getsplines(genie, cfg; dir)
    @test totalxsec(SplineSet(path), :numubar, :H1; current = :CC)(1.0) > 0
    @test (@test_logs getsplines(genie, cfg; dir)) == path     # found, not computed again
end
