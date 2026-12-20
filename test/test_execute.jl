@testset "Running commands" begin
    backend = LocalBackend()
    dir = mktempdir()

    @testset "Success: everything printed goes to the log" begin
        log = NuGENIE.run!(backend, `sh -c 'echo to stdout; echo to stderr >&2'`;
                           workdir = dir, log = "ok.log")
        @test log == joinpath(dir, "ok.log")
        @test readlines(log) == ["to stdout", "to stderr"]

        # It runs in the work folder
        NuGENIE.run!(backend, `sh -c 'echo made > out.txt'`; workdir = dir, log = "made.log")
        @test read(joinpath(dir, "out.txt"), String) == "made\n"
    end

    @testset "Failure: a GENIEError with the end of the log" begin
        cmd = `sh -c 'seq 1 20; exit 3'`
        err = try
            NuGENIE.run!(backend, cmd; workdir = dir, log = "fail.log")
        catch e
            e
        end
        @test err isa GENIEError
        @test err.cmd == cmd
        @test err.exitcode == 3
        @test err.log == joinpath(dir, "fail.log")
        @test err.tail == string.(11:20)

        message = sprint(showerror, err)
        @test startswith(message, "GENIEError: `sh -c seq 1 20; exit 3` failed with exit code 3")
        @test occursin("fail.log", message)
        @test endswith(message, "\n    20")

        # Stopped by a signal: 128 + 15 for SIGTERM, as shells say. Blank lines are
        # left out of the tail.
        err = try
            NuGENIE.run!(backend, `sh -c 'echo bye; echo; kill -TERM $$'`;
                         workdir = dir, log = "killed.log")
        catch e
            e
        end
        @test err.exitcode == 143
        @test err.tail == ["bye"]
    end

    @testset "Work folders" begin
        @test_throws ArgumentError NuGENIE.run!(backend, `true`;
                                                workdir = joinpath(dir, "missing"), log = "x.log")
        # On macOS a container can only use a folder in the home folder (Colima);
        # the check comes before anything runs, so no Docker is needed
        if Sys.isapple()
            @test_throws ArgumentError NuGENIE.run!(ContainerBackend("nugenie/genie:3.08.00"),
                                                    `true`; workdir = mktempdir(), log = "x.log")
        end
    end
end
