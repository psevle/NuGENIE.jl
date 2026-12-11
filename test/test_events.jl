using LorentzVectorHEP

@testset "Events" begin
    fixtures = joinpath(@__DIR__, "fixtures")
    rt = RooTrackerFile(joinpath(fixtures, "numu_O16_CC.gtrac.root"))
    gst = GSTFile(joinpath(fixtures, "numu_O16_CC.gst.root"))    # the same events

    @testset "GHepStatus" begin
        @test GHepStatus(1) == StableFinalState
        @test GHepStatus(-1) == UndefinedStatus
        @test Int(NucleonClusterTarget) == 16
        @test_throws ArgumentError GHepStatus(5)    # no such status in GENIE
    end

    @testset "One event" begin
        ev = Event(rt, 1)
        @test ev.number == 0
        @test ev.interaction == parse(InteractionKey, rt.EvtCode[1])
        @test to_1e38cm2(ev.xsec) ≈ rt.EvtXSec[1]
        @test ev.weight == 1
        @test ev.vertex == (0, 0, 0, 0)
        @test length(ev.particles) == 11
        ν, O16, μ = ev.particles[1], ev.particles[2], ev.particles[5]
        @test (ν.pdg, ν.status) == (14, InitialState)
        @test (O16.pdg, O16.status) == (1000080160, InitialState)
        @test (μ.pdg, μ.status) == (13, StableFinalState)
        # GENIE stores (px, py, pz, E); a LorentzVector is (E, px, py, pz)
        @test energy(ν.p4) == gst.Ev[1]
        @test pz(ν.p4) == gst.Ev[1]                # the neutrino flies along z
        @test mass(μ.p4) ≈ 0.10566 rtol = 1e-6     # GENIE's muon mass
        # Mothers and daughters, counted from 1
        @test μ.mothers == 1:1
        @test ν.daughters == 5:5
        @test O16.daughters == 3:4
        @test isempty(ν.mothers) && isempty(μ.daughters)
        @test repr(ev) == "Event(0, nu:14;tgt:1000080160;N:2112;q:1(v);proc:Weak[CC],DIS;, 11 particles)"
        @test repr(μ) == "Particle(13, StableFinalState, E = 0.74 GeV)"
    end

    @testset "All events" begin
        events = collect(readevents(rt))
        @test length(events) == 1000
        @test eltype(events) == Event
        @test [ev.number for ev in events] == gst.iev
        @test [energy(ev.particles[1].p4) for ev in events] == gst.Ev
        # The final state: the muon and gst's nf particles
        @test [count(p -> p.status == StableFinalState, ev.particles) for ev in events] ==
              gst.nf .+ 1
        # Every particle is among its first mother's daughters. Hadrons from a DIS
        # string have two mothers, the quark and the diquark (event 44: particles 7
        # and 8), but GENIE lists them as daughters of the quark only.
        @test all(all(isempty(p.mothers) || i in ev.particles[first(p.mothers)].daughters
                      for (i, p) in enumerate(ev.particles))
                  for ev in events)
        @test events[44].particles[9].mothers == 7:8
        @test isempty(events[44].particles[8].daughters)
        # Q² = -(k - k′)², from the neutrino and muon four-momenta, agrees with gst
        Q2 = map(events) do ev
            k = ev.particles[1].p4
            k′ = only(p.p4 for p in ev.particles if p.pdg == 13 && p.status == StableFinalState)
            q = k - k′
            -(q.t^2 - q.x^2 - q.y^2 - q.z^2)
        end
        @test maximum(abs.(Q2 .- gst.Q2)) < 1e-12
    end
end
