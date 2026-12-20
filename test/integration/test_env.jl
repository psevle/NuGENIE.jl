# Checks that a GENIEEnvironment can describe a real GENIE install completely: the
# container's GENIE runs with only the variables it gives, because `env -i` empties
# the environment first. The library path is LD_LIBRARY_PATH: the container is Linux.
@testset "GENIE environment in the container" begin
    container = ContainerBackend("nugenie/genie:3.08.00")
    genie = GENIEEnvironment("/opt/genie"; root = "/opt/root",
                             libdirs = ["/opt/lhapdf/lib", "/opt/pythia8/lib"],
                             pythia8data = "/opt/pythia8/share/Pythia8/xmldoc")
    vars = NuGENIE.environment(genie; base = Dict("PATH" => "/usr/bin:/bin"),
                               libvar = "LD_LIBRARY_PATH")

    # A work folder in the package's output folder (git-ignored): with Colima it must
    # be in the home folder, which the system's temporary folder isn't
    workdir = mktempdir(mkpath(joinpath(pkgdir(NuGENIE), "output")))
    cp(joinpath(pkgdir(NuGENIE), "test", "fixtures", "xsec_O16_numu_CC.xml"),
       joinpath(workdir, "xsec.xml"))

    # 5 ν_μ CC DIS events at 5 GeV on ¹⁶O, which use GENIE, ROOT, LHAPDF and Pythia 8.
    # Returns gevgen's exit code.
    function gevgen(vars, runnumber)
        assignments = ["$name=$value" for (name, value) in vars]
        cmd = `env -i $assignments gevgen -n 5 -p 14 -t 1000080160 -e 5
               --tune G18_02a_00_000 --cross-sections xsec.xml
               --event-generator-list CCDIS --seed 1 -r $runnumber`
        process = run(pipeline(ignorestatus(NuGENIE.command(container, cmd; workdir));
                               stdout = devnull, stderr = devnull))
        return process.exitcode
    end

    @test gevgen(vars, 1) == 0
    @test isfile(joinpath(workdir, "gntp.1.ghep.root"))

    # Each part matters: without the library path GENIE's programs can't start (127:
    # libraries not found), and without GENIE gevgen crashes
    @test gevgen(filter(v -> first(v) != "LD_LIBRARY_PATH", vars), 2) == 127
    @test gevgen(filter(v -> first(v) != "GENIE", vars), 3) != 0
end
