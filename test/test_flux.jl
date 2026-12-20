@testset "Fluxes" begin
    @testset "Mono" begin
        flux = Mono(1.5)
        @test NuGENIE.energyrange(flux) == (1.5, 1.5)
        @test NuGENIE.fluxargs(flux) == ["-e", "1.5"]
        @test NuGENIE.writeflux(flux, mktempdir()) === nothing
        @test Mono(2).energy === 2.0
        for energy in (0, -1, Inf, NaN)
            @test_throws ArgumentError Mono(energy)
        end
    end

    @testset "FormulaFlux" begin
        flux = FormulaFlux("x*exp(-x)", 0.5, 10)
        @test NuGENIE.energyrange(flux) == (0.5, 10.0)
        @test NuGENIE.fluxargs(flux) == ["-e", "0.5,10.0", "-f", "x*exp(-x)"]
        @test NuGENIE.writeflux(flux, mktempdir()) === nothing
        @test_throws ArgumentError FormulaFlux(" ", 0.5, 10)
        @test_throws ArgumentError FormulaFlux("x", 10, 0.5)
        @test_throws ArgumentError FormulaFlux("x", 1, 1)
        @test_throws ArgumentError FormulaFlux("x", -1, 10)
        @test_throws ArgumentError FormulaFlux("x", 0.5, Inf)
    end

    @testset "HistFlux" begin
        edges = [0.5, 1.0, 2.0, 4.0]
        values = [3.0, 2.0, 1.0]
        flux = HistFlux(edges, values)
        @test NuGENIE.energyrange(flux) == (0.5, 4.0)
        @test NuGENIE.fluxargs(flux) == ["-e", "0.5,4.0", "-f", "flux.txt"]

        # The file: the bins' centres, and the outer edges with the end bins' values
        dir = mktempdir()
        path = NuGENIE.writeflux(flux, dir)
        @test path == joinpath(dir, "flux.txt")
        @test readlines(path) == ["0.5 3.0", "0.75 3.0", "1.5 2.0", "3.0 1.0", "4.0 1.0"]
        @test_throws ArgumentError NuGENIE.writeflux(flux, joinpath(dir, "missing"))

        # A copy: changing the arrays afterwards doesn't change the flux
        values[1] = -1
        @test flux.values == [3.0, 2.0, 1.0]

        @test HistFlux(0:2, [1, 2]).edges == [0.0, 1.0, 2.0]
        @test_throws ArgumentError HistFlux([0.5, 1.0], [1.0, 2.0])        # 2 edges, 2 values
        @test_throws ArgumentError HistFlux([0.5], Float64[])              # no bins
        @test_throws ArgumentError HistFlux([0.5, 2.0, 1.0], [1.0, 1.0])   # not increasing
        @test_throws ArgumentError HistFlux([-1.0, 1.0], [1.0])            # below zero energy
        @test_throws ArgumentError HistFlux([0.5, 1.0, 2.0], [1.0, -1.0])  # negative flux
        @test_throws ArgumentError HistFlux([0.5, 1.0, 2.0], [0.0, 0.0])   # no flux at all
    end

    @testset "FluxFile" begin
        src = mktempdir()
        text = joinpath(src, "beam.data")
        write(text, "0.5 1.0\n4.0 2.0\n")
        flux = FluxFile(text, 0.5, 4)
        @test NuGENIE.energyrange(flux) == (0.5, 4.0)
        @test NuGENIE.fluxargs(flux) == ["-e", "0.5,4.0", "-f", "beam.data"]

        # Copied into the work folder, where GENIE (maybe in a container) can read it ...
        dir = mktempdir()
        @test NuGENIE.writeflux(flux, dir) == joinpath(dir, "beam.data")
        @test read(joinpath(dir, "beam.data"), String) == "0.5 1.0\n4.0 2.0\n"
        # ... unless it's there already
        @test NuGENIE.writeflux(flux, src) == text

        # A histogram in a ROOT file, given to gevgen as file,histogram
        root = joinpath(src, "beam.root")
        write(root, "")   # only its name matters here
        @test NuGENIE.fluxargs(FluxFile(root, 0.5, 4; histogram = "numu")) ==
              ["-e", "0.5,4.0", "-f", "beam.root,numu"]
        @test_throws ArgumentError FluxFile(root, 0.5, 4)                      # which histogram?
        @test_throws ArgumentError FluxFile(text, 0.5, 4; histogram = "numu")  # not ROOT
        @test_throws ArgumentError FluxFile(joinpath(src, "missing.data"), 0.5, 4)
        @test_throws ArgumentError FluxFile(text, 4, 0.5)
    end
end
