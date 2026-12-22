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

@testset "Computing splines side by side" begin
    genie = GENIEInstall(ContainerBackend("nugenie/genie:3.08.00"))
    dir = mktempdir(mkpath(joinpath(pkgdir(NuGENIE), "output")))

    # CCQE on a free proton and a free neutron: ν_μ n and ν̄_μ p. The other two pairs
    # have no CCQE, and gmkspl writes no splines for them.
    neutron = 1000000010
    cfg = SplineConfig(probes = [:numu, :numubar], targets = [:H1, neutron], emax = 2,
                       tune = "G18_02a_00_000", seed = 1, generatorlist = "CCQE")
    path = getsplines(genie, cfg; dir, jobs = 2)
    found = Set((s.key.probe, s.key.target) for s in readsplinexml(path).splines)
    @test found == Set([(14, neutron), (-14, 1000010010)])
end
