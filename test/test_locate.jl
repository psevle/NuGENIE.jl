@testset "GENIE install" begin
    @testset "Tunes from the config folders" begin
        dirs = """
            /opt/genie/config/AR23_20i
            /opt/genie/config/AR23_20i/AR23_20i_01_000
            /opt/genie/config/AR23_20i/notes
            /opt/genie/config/G18_02a
            /opt/genie/config/G18_02a/G18_02a_02_11b
            /opt/genie/config/G18_10a
            /opt/genie/config/G18_10a/AR23_20i_01_001
            /opt/genie/config/misc
            """
        # Skipped: a folder that isn't a tune (notes, misc), and a tune under another
        # model configuration's folder, which GENIE can't find (G18_10a/AR23_20i_01_001;
        # GENIE 3.08 has three, e.g. G24_20k/G24_20i_06_22c)
        tunes = NuGENIE._parse_tunes(dirs, "/opt/genie/config")
        @test tunes == Tune.(["AR23_20i_00_000", "AR23_20i_01_000", "G18_02a_00_000",
                              "G18_02a_02_11b", "G18_10a_00_000"])
    end

    @testset "Generator lists" begin
        xml = """
            <?xml version="1.0" encoding="ISO-8859-1"?>
            <alg_conf>
              <param_set name="CCQE">
                <param type="int" name="NGenerators"> 1 </param>
              </param_set>
              <param_set name="CC"> </param_set>
            </alg_conf>
            """
        @test NuGENIE._parse_generatorlists(xml) == ["Default", "CCQE", "CC"]
    end

    @testset "hastune, show" begin
        tunes = Tune.(["AR23_20i_00_000", "G18_02a_00_000", "G18_02a_02_11b"])
        genie = GENIEInstall(LocalBackend(), "/opt/genie", v"3.8.0", v"6.34.0",
                             ["gevgen", "gmkspl"], tunes, ["Default", "CC"])
        @test hastune(genie, "G18_02a_02_11b")
        @test hastune(genie, Tune("AR23_20i_00_000"))
        @test hastune(genie, "G18_02a_00_123")      # untuned: only its CMC is needed
        @test !hastune(genie, "G18_02a_02_11a")
        @test !hastune(genie, "G18_10a_00_000")
        @test_throws ArgumentError hastune(genie, "not a tune")
        @test repr(genie) ==
              "GENIEInstall(GENIE 3.8.0 at /opt/genie, ROOT 6.34.0, 3 tunes, 2 generator lists)"
    end

    # With no GENIE on this machine (as on CI), a clear error
    if !haskey(ENV, "GENIE")
        @test_throws ErrorException GENIEInstall(LocalBackend())
    end
end
