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

    @testset "Stuck programs are stopped" begin
        # Like gevgen below threshold: the same message, forever
        cmd = `sh -c 'while true; do echo "No interaction could be selected"; sleep 0.001; done'`
        seconds = @elapsed err = try
            NuGENIE.run!(backend, cmd; workdir = dir, log = "stuck.log")
        catch e
            e
        end
        @test err isa GENIEError
        @test err.exitcode == 143
        @test occursin("below the threshold", err.hint)
        @test seconds < 60

        message = "No interaction could be selected\n"
        @test NuGENIE._isstuck(message^100)
        @test !NuGENIE._isstuck(message^50 * "an event\n"^1000)
    end

    @testset "Long logs and hints" begin
        # Only the end of a long log is read
        path = joinpath(dir, "long.log")
        write(path, "start\n" * "x"^200_000 * "\nend\n")
        text = NuGENIE._logend(path)
        @test sizeof(text) == NuGENIE.LOG_TAIL_BYTES
        @test endswith(text, "x\nend\n")

        @test occursin("tune", NuGENIE._hint("FATAL : No valid tune directory associated", 69))
        @test occursin("memory", NuGENIE._hint("", 137))
        @test NuGENIE._hint("something else", 1) === nothing
        err = GENIEError(`gevgen`, 137, "a.log", ["last words"], "a hint")
        @test endswith(sprint(showerror, err), "\n    last words\nHint: a hint")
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
