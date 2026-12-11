# Cross sections

This tutorial reads a GENIE cross-section spline file and computes total and
per-process cross sections from it, with no GENIE installed. It uses the files in
NuGENIE's `test/fixtures`: the ν_μ charged-current splines for ¹⁶O, made with
GENIE 3.08 (tune `G18_02a_00_000`), and 1000 events generated from them.

## Reading a spline file

GENIE's `gmkspl` writes the cross section of every interaction it can simulate as a
spline: values at a set of energies (knots), to be interpolated in between.
[`SplineSet`](@ref) reads such a file:

```@example xsec
using NuGENIE
fixtures = pkgdir(NuGENIE, "test", "fixtures")
set = SplineSet(joinpath(fixtures, "xsec_O16_numu_CC.xml"))
```

Each spline belongs to one interaction, identified by an [`InteractionKey`](@ref)
and written in GENIE's own notation: probe (`nu`), target (`tgt`), hit nucleon
(`N`), hit quark (`q`), current and process (`proc`), and more:

```@example xsec
interactions = sort!(interactionstring.(keys(set)))
foreach(println, interactions[1:6])
```

## One interaction

A spline is looked up by its interaction, as an `InteractionKey` or as GENIE's
string, and called with an energy in GeV. Here, quasi-elastic scattering on a
neutron, ν_μ n → μ⁻ p:

```@example xsec
qe = set["nu:14;tgt:1000080160;N:2112;proc:Weak[CC],QES;"]
```

```@example xsec
qe(1.0)
```

The value is in GeV⁻² (natural units, as GENIE stores it) and per nucleus: per
¹⁶O, for all 8 of its neutrons together. [`to_1e38cm2`](@ref) converts it to the
usual 10⁻³⁸ cm²:

```@example xsec
to_1e38cm2(qe(1.0))
```

Between the knots the spline is interpolated exactly as GENIE does it, so the
numbers are GENIE's own, not just close to them. Outside the knots, here
0.01–10 GeV, it is 0.

## The total cross section

[`totalxsec`](@ref) adds up every spline of a probe on a target; `current` and
`process` select a part of them. The total charged-current cross section, per ¹⁶O
nucleus and, as σ/E, per nucleon:

```@example xsec
σ = totalxsec(set, :numu, :O16; current = :CC)
for E in (0.5, 1.0, 2.0, 5.0, 10.0)
    σE = to_1e38cm2(σ(E))
    println(rpad("$E GeV", 9), lpad(round(σE; digits = 2), 7), " × 10⁻³⁸ cm²    σ/E per nucleon: ",
            round(σE / 16 / E; digits = 3), " × 10⁻³⁸ cm²/GeV")
end
```

## By process

The same sum, one process at a time: quasi-elastic (QES), meson exchange or 2p2h
(MEC), resonance production (RES), deep inelastic scattering (DIS) and coherent
pion production (COH). Values in 10⁻³⁸ cm² per ¹⁶O nucleus:

```@example xsec
energies = (0.5, 1.0, 2.0, 5.0, 10.0)
println(rpad("", 6), join(lpad.(string.(energies, " GeV"), 10)))
for process in (:QES, :MEC, :RES, :DIS, :COH)
    σp = totalxsec(set, :numu, :O16; process)
    println(rpad(process, 6), join(lpad.(round.(to_1e38cm2.(σp.(energies)); digits = 2), 10)))
end
```

Quasi-elastic scattering dominates below 1 GeV, resonance production takes over
above it, and deep inelastic scattering above a few GeV.

## Per nucleon, and target mixtures

A [`TargetMix`](@ref) gives the cross section per nucleon instead, as GENIE
weights a mixture of nuclei. For pure ¹⁶O that is the total divided by 16:

```@example xsec
σn = totalxsec(set, :numu, TargetMix(:O16); current = :CC)
to_1e38cm2(σn(1.0)), to_1e38cm2(σ(1.0)) / 16
```

A mixture such as `WATER` needs splines for every nucleus in it: this file has
none for hydrogen, so `totalxsec(set, :numu, WATER)` throws an `ArgumentError`.

## Checking against GENIE

GENIE's tool `gspl2root` computes the same total from the same file. Its output,
100 energies from 0.01 to 9.99 GeV in 10⁻³⁸ cm², is stored with the fixtures:

```@example xsec
reference = [parse.(Float64, split(line))
             for line in eachline(joinpath(fixtures, "xsec_O16_numu_CC_totcc.txt"))]
E = first.(reference)
σ_genie = last.(reference)
σ_nugenie = to_1e38cm2.(σ.(E))
maximum(abs(a / b - 1) for (a, b) in zip(σ_nugenie, σ_genie) if b > 0)
```

The largest relative difference is at the level of rounding errors. (Below the
threshold both are exactly 0, hence the `if b > 0`.)

## Cross sections in events

Every generated event records the cross section of its own interaction at its
neutrino energy, so the events can be checked against the splines too.
[`readevents`](@ref) reads the events of a rootracker file:

```@example xsec
events = collect(readevents(joinpath(fixtures, "numu_O16_CC.gtrac.root")))
ev = first(events)
```

```@example xsec
Eν = ev.particles[1].p4.t            # the neutrino comes first; t is the energy
ev.xsec, set[ev.interaction](Eν)
```

How often each process occurs in the 1000 events:

```@example xsec
for process in (:QES, :MEC, :RES, :DIS, :COH)
    println(rpad(process, 6), count(ev -> ev.interaction.process == process, events))
end
```

The events were generated with the flux E e⁻ᴱ (E in GeV, highest at 1 GeV) between
0.5 and 10 GeV, so each process occurs in proportion to its cross section averaged
over that flux.
