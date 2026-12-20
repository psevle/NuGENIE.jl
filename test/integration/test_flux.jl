# GENIE saves the flux it draws its events' energies from as the histogram `spectrum`
# in input-flux.root, in the work folder. These tests run gevgen for one event with
# each kind of flux file, and compare that histogram with the flux given.
@testset "Fluxes in the container" begin
    container = ContainerBackend("nugenie/genie:3.08.00")
    xsec = joinpath(pkgdir(NuGENIE), "test", "fixtures", "xsec_O16_numu_CC.xml")

    # Runs gevgen with `flux` in a new work folder; returns GENIE's flux histogram (a
    # Dict, as UnROOT reads it) and the folder
    function genieflux(flux)
        workdir = mktempdir(mkpath(joinpath(pkgdir(NuGENIE), "output")))
        cp(xsec, joinpath(workdir, "xsec.xml"))
        NuGENIE.writeflux(flux, workdir)
        cmd = `gevgen -n 1 -p 14 -t 1000080160 $(NuGENIE.fluxargs(flux))
               --tune G18_02a_00_000 --cross-sections xsec.xml
               --event-generator-list CCQE --seed 1`
        NuGENIE.run!(container, cmd; workdir, log = "gevgen.log")
        # UnROOT is loaded by NuGENIE (import UnROOT), so it can be reached through it
        file = NuGENIE.UnROOT.ROOTFile(joinpath(workdir, "input-flux.root"))
        return file["spectrum"], workdir
    end

    # Fractions of a histogram's entries in n equal groups of its bins
    function fractions(spectrum, n)
        counts = spectrum[:fN][2:end-1]   # without the underflow and overflow bins
        return [sum(group) for group in Iterators.partition(counts, length(counts) ÷ n)] ./
               sum(counts)
    end

    @testset "HistFlux" begin
        flux = HistFlux(0.5:0.25:3.0, 10:-1:1)
        spectrum, workdir = genieflux(flux)
        @test (spectrum[:fXaxis_fXmin], spectrum[:fXaxis_fXmax]) == (0.5, 3.0)
        @test spectrum[:fEntries] == 100_000
        # Each of our 10 bins holds 30 of GENIE's 300; the flux per bin is value × width
        @test maximum(abs, fractions(spectrum, 10) .- flux.values ./ sum(flux.values)) < 0.01

        # GENIE's histogram as a FluxFile: used as it is, bin by bin
        beam = joinpath(workdir, "beam.root")
        cp(joinpath(workdir, "input-flux.root"), beam)
        again, _ = genieflux(FluxFile(beam, 0.5, 3.0; histogram = "spectrum"))
        @test again[:fN] == spectrum[:fN]
    end

    @testset "FormulaFlux" begin
        spectrum, _ = genieflux(FormulaFlux("x*exp(-x)", 0.5, 3.0))
        # x e⁻ˣ integrates to -(x + 1) e⁻ˣ
        F(x) = -(x + 1) * exp(-x)
        edges = range(0.5, 3.0; length = 11)
        expected = diff(F.(edges)) ./ (F(3.0) - F(0.5))
        @test maximum(abs, fractions(spectrum, 10) .- expected) < 0.01
    end
end
