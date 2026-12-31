@testset "Backends" begin
    cmd = `gevgen -n 10 --seed 1234`
    image = "nugenie/genie:3.08.00"

    @testset "LocalBackend" begin
        backend = LocalBackend()
        @test backend isa NuGENIE.AbstractBackend
        @test NuGENIE.command(backend, cmd) == cmd

        dir = mktempdir()
        c = NuGENIE.command(backend, cmd; workdir = dir)
        @test c.exec == cmd.exec
        @test c.dir == dir
        # Really runs it, here, in that folder
        @test readchomp(NuGENIE.command(backend, `pwd`; workdir = dir)) == realpath(dir)
        @test_throws ArgumentError NuGENIE.command(backend, cmd; workdir = joinpath(dir, "missing"))
    end

    @testset "ContainerBackend" begin
        backend = ContainerBackend(image)
        @test backend isa NuGENIE.AbstractBackend
        @test (backend.image, backend.runtime, backend.platform) == (image, "docker", "linux/amd64")
        @test NuGENIE.command(backend, cmd) ==
              `docker run --rm --init --platform linux/amd64 $image gevgen -n 10 --seed 1234`

        podman = ContainerBackend(image; runtime = "podman", platform = nothing)
        @test NuGENIE.command(podman, cmd) == `podman run --rm --init $image gevgen -n 10 --seed 1234`

        dir = mktempdir()
        @test NuGENIE.command(backend, cmd; workdir = dir) ==
              `docker run --rm --init --platform linux/amd64 -v $dir:/work -w /work $image gevgen -n 10 --seed 1234`
        @test_throws ArgumentError NuGENIE.command(backend, cmd; workdir = joinpath(dir, "missing"))

        # A relative work folder is mounted by its absolute path
        cd(dir) do
            mkdir("run1")
            c = NuGENIE.command(backend, cmd; workdir = "run1")
            @test "$(abspath("run1")):/work" in c.exec
        end
    end
end
