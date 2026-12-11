@testset "Tunes" begin
    @testset "Parts of the name" begin
        t = Tune("G18_02a_00_000")
        @test t.name == "G18_02a_00_000"
        @test t.cmc == "G18_02a"
        @test t.tunedparams == "00"
        @test t.fitdata == "000"
        @test !istuned(t)

        t = Tune("G18_10a_02_11b")
        @test (t.cmc, t.tunedparams, t.fitdata) == ("G18_10a", "02", "11b")
        @test istuned(t)

        @test Tune("AR23_20i_00_000").cmc == "AR23_20i"
        @test Tune("GDNu20_01a_00_000").cmc == "GDNu20_01a"     # mixed-case prefix
        @test Tune(SubString("xG18_02a_00_000", 2)).name == "G18_02a_00_000"
    end

    @testset "Invalid names" begin
        for bad in ("", "G18_02a", "G18_02a_00", "G18_02a_00_00", "G18_02A_00_000",
                    "18_02a_00_000", "G18-02a-00-000", " G18_02a_00_000",
                    "G18_02a_00_000 ", "G18_02a_00_000\n")
            @test_throws ArgumentError Tune(bad)
        end
    end

    @testset "Equality, printing, commands" begin
        t = Tune("AR23_20i_00_000")
        @test t == Tune("AR23_20i_00_000")
        @test t != Tune("AR23_20i_01_000")
        @test length(Set([t, Tune("AR23_20i_00_000")])) == 1
        @test Tune(t) === t

        @test string(t) == "AR23_20i_00_000"
        @test "--tune $t" == "--tune AR23_20i_00_000"
        @test repr(t) == "Tune(\"AR23_20i_00_000\")"
        @test `gevgen --tune $t` == `gevgen --tune AR23_20i_00_000`
    end
end
