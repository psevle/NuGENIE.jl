# Configuration: what a GENIE program should do, check before anything runs
#
# A config holds everything one GENIE program needs, and checks it when it's built,
# without GENIE: mistakes GENIE doesn't catch, or catches only after a long wait, are
# reported at once. cli.jl turns a config into commands.

"""
    GenerationConfig(; probe, target, flux, tune, splines, nevents, seed,
                     generatorlist = "Default", runnumber = 0)

Everything `gevgen` needs to generate events; `Cmd(cfg)` gives its command.

| Keyword | Example | Meaning |
|---|---|---|
| `probe` | `:numu`, `-14` | the neutrino, as a name or a PDG code |
| `target` | `:O16`, `WATER` | a nucleus or a [`TargetMix`](@ref) |
| `flux` | `Mono(1)` | the neutrinos' energies: a [`NuGENIE.AbstractFlux`](@ref) |
| `tune` | `"G18_02a_00_000"` | a [`Tune`](@ref) or its name |
| `splines` | `"xsec.xml"` | the cross-section spline file, as `gmkspl` writes it |
| `nevents` | `10_000` | how many events |
| `seed` | `42` | the random number seed, from 1 to 2³²−1: **required** |
| `generatorlist` | `"CC"` | which interactions: one of the install's event generator lists |
| `runnumber` | `1` | the run number, in the output file's name: `gntp.<run>.ghep.root` |

Checked when built:
- the probe is a neutrino, `nevents ≥ 1` and `runnumber ≥ 0`.
- the seed is given, and from 1 to 2³²−1: GENIE picks a random seed for 0, and uses
  only the lowest 32 bits of larger ones.
- the spline file was made with `tune`, and has splines for the probe on every
  target, up to the flux's highest energy. Otherwise `gevgen` computes the missing
  cross sections itself (minutes to hours), and above the splines' energies it loops
  forever without generating an event.

The GENIE install that runs it must also have its tune and generator list: see
[`NuGENIE.checkconfig`](@ref).
"""
struct GenerationConfig
    probe::Int
    target::TargetMix
    flux::AbstractFlux
    tune::Tune
    splines::String
    nevents::Int
    seed::Int
    generatorlist::String
    runnumber::Int
    function GenerationConfig(; probe, target, flux::AbstractFlux, tune,
                              splines::AbstractString, nevents::Integer, seed::Integer,
                              generatorlist::AbstractString = "Default",
                              runnumber::Integer = 0)
        code = pdgcode(probe)
        abs(code) in (12, 14, 16) ||
            throw(ArgumentError("the probe must be a neutirno (±12, ±14 or ±16), got $code"))
        mix = TargetMix(target)
        tune = Tune(tune)
        nevents >= 1 || throw(ArgumentError("nevents must be at least 1, got $nevents"))
        1 <= seed <= typemax(UInt32) ||
            throw(ArgumentError("the seed must be from 1 to $(typemax(UInt32)), got " *
                                "$seed: GENIE picks a random seed for 0, and uses only " *
                                "the lowest 32 bits of larger ones"))
        runnumber >= 0 || throw(ArgumentError("runnumber can't be negative, git $runnumber"))
        isempty(generatorlist) && throw(ArgumentError("generatorlist can't be empty"))
        _checksplines(splines, code, mix, tune, flux)
        return new(code, mix, flux, tune, abspath(splines), nevents, seed, generatorlist,
                   runnumber)
    end
end

# The spline file must be one GENIE will use, and cover everything it will be asked
# for: otherwise gevgen computes the missing cross sections itself (minutes to
# hours), or, above the splits' energies, loops forever without selecting an
# interaction (and fills its log with warnings)
function _checksplines(path, probe, mix, tune, flux)
    file = readsplinexml(path)
    file.tune == tune.name ||
        throw(ArgumentError("the splines in $path are for tune $(file.tune), not " *
                            "$tune: GENIE would ignore them"))
    emax = last(energyrange(flux))
    for (nucleus, _) in mix
        target = pdgcode(nucleus)
        splines = filter(s -> s.key.probe == probe && s.key.target == target, file.splines)
        isempty(splines) &&
            throw(ArgumentError("$path has no splines for probe $probe on target " *
                                "$target: GENIE would compute them itself"))
        top = minimum(s -> last(s.energies), splines)
        emax <= top ||
            throw(ArgumentError("the flux reaches $emax GeV, but the splines for target " *
                                "$target stop at $top GeV: above that GENIE can't " *
                                "select an interaction, and loops forever"))
    end
end

"""
    NuGENIE.checkconfig(install, cfg) -> cfg

Checks that the GENIE install `install` can run `cfg`: that it has `cfg`'s tune and
event generator list. Throws an `ArgumentError` if not.
"""
function checkconfig(install::GENIEInstall, cfg::GenerationConfig)
    hastune(install, cfg.tune) ||
        throw(ArgumentError("GENIE $(install.version) at $(install.path) has no tune " *
                            "$(cfg.tune)"))
    cfg.generatorlist in install.generatorlists ||
        throw(ArgumentError("GENIE $(install.version) has no event generator list " *
                            "\"$(cfg.generatorlist)\"; it has " *
                            join(install.generatorlists, ", ")))
    return cfg
end
