@testset "GENIE environment" begin
    env = GENIEEnvironment("/opt/genie"; root = "/opt/root",
                           libdirs = ["/opt/lhapdf/lib", "/opt/pythia8/lib"],
                           pythia8data = "/opt/pythia8/share/Pythia8/xmldoc")
    @test env.lhapath === nothing
    @test isempty(env.gxmlpath)

    @testset "Variables" begin
        base = Dict("PATH" => "/usr/bin:/bin", "HOME" => "/home/me")
        vars = Dict(NuGENIE.environment(env; base, libvar = "LD_LIBRARY_PATH"))
        @test vars == Dict(
            "GENIE" => "/opt/genie",
            "ROOTSYS" => "/opt/root",
            "PATH" => "/opt/genie/bin:/opt/root/bin:/usr/bin:/bin",
            "LD_LIBRARY_PATH" => "/opt/genie/lib:/opt/root/lib:/opt/lhapdf/lib:/opt/pythia8/lib",
            "PYTHIA8DATA" => "/opt/pythia8/share/Pythia8/xmldoc")

        # Only what's given; an existing library path is kept, behind GENIE's
        vars = Dict(NuGENIE.environment(GENIEEnvironment("/g");
                                        base = Dict("LD_LIBRARY_PATH" => "/x"),
                                        libvar = "LD_LIBRARY_PATH"))
        @test vars == Dict("GENIE" => "/g", "PATH" => "/g/bin", "LD_LIBRARY_PATH" => "/g/lib:/x")

        vars = Dict(NuGENIE.environment(GENIEEnvironment("/g"; lhapath = "/pdfs",
                                                         gxmlpath = ["/a", "/b"]);
                                        base = Dict{String,String}()))
        @test vars["LHAPATH"] == "/pdfs"
        @test vars["GXMLPATH"] == "/a:/b"
        @test haskey(vars, Sys.isapple() ? "DYLD_LIBRARY_PATH" : "LD_LIBRARY_PATH")
    end

    @testset "On a LocalBackend" begin
        before = copy(ENV)
        backend = LocalBackend(env)
        @test backend.env === env
        @test LocalBackend().env === nothing
        @test repr(LocalBackend()) == "LocalBackend()"

        # Really in the command's environment, here
        c = NuGENIE.command(backend, `printenv GENIE`)
        @test readchomp(c) == "/opt/genie"
        @test "PYTHIA8DATA=/opt/pythia8/share/Pythia8/xmldoc" in c.env

        dir = mktempdir()
        c = NuGENIE.command(backend, `printenv ROOTSYS`; workdir = dir)
        @test readchomp(c) == "/opt/root"
        @test c.dir == dir

        # ... and only there: Julia's own ENV is as it was
        @test copy(ENV) == before
    end
end
