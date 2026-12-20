# Needs Docker (Colima) and the image nugenie/genie:3.08.00 from containers/Dockerfile.
# The numbers are those of GENIE 3.08.00: update them with the pinned version.
@testset "GENIE install in the container" begin
    genie = GENIEInstall(ContainerBackend("nugenie/genie:3.08.00"))
    @test genie.path == "/opt/genie"
    @test genie.version == v"3.8.0"
    @test genie.rootversion == v"6.34.0"
    @test issubset(["genie-config", "gevgen", "gmkspl", "gntpc", "gspl2root"], genie.programs)

    @test length(genie.tunes) == 96      # 45 model configurations, 51 tuned variants
    @test hastune(genie, "G18_02a_00_000")       # the fixtures' tune
    @test hastune(genie, "AR23_20i_00_000")
    @test hastune(genie, "G18_02a_02_11b")
    @test !hastune(genie, "G18_02a_09_999")
    # 3.08 also has config/G24_20k/G24_20i_06_22c: a tune under another model
    # configuration's folder, which GENIE can't find, so it doesn't count
    @test hastune(genie, "G24_20i_06_22c")
    @test !hastune(genie, "G24_20k_06_22c")

    @test length(genie.generatorlists) == 78     # 77 shared lists, and Default
    @test issubset(["Default", "CC", "NC", "CCQE", "CCMEC"], genie.generatorlists)

    @test_throws ErrorException GENIEInstall(ContainerBackend("nugenie/genie:3.08.00";
                                                              runtime = "no-such-runtime"))
end
