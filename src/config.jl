# Configurations: what a GENIE program should do, checked before anything runs
#
# A config holds everything one GENIE program needs, and checks it when it's built,
# without GENIE: mistakes GENIE doesn't catch, or catches only after a long wait, are
# reported at once. cli.jl turns a config into its command.

"""
    NuGENIE.AbstractConfig

What one GENIE program should do: [`GenerationConfig`](@ref) for `gevgen`,
[`SplineConfig`](@ref) for `gmkspl` and [`ConvertConfig`](@ref) for `gntpc`.
"""
abstract type AbstractConfig end

"""
    GenerationConfig(; probe, target, flux, tune, splines, nevents, seed,
                     generatorlist = "Default", runnumber = 0)
    GenerationConfig(cfg; nevents, seed, runnumber)

Everything `gevgen` needs to generate events; `Cmd(cfg)` gives its command. The second
form is a copy of `cfg` with other numbers.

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
  forever without generating an event. A proton or neutron in a mix may lack
  splines, with warning: it may have no such interactions.

The GENIE install that runs it must also have its tune and generator list: see
[`NuGENIE.checkconfig`](@ref).
"""
struct GenerationConfig <: AbstractConfig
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
        code = _neutrino(probe)
        mix = TargetMix(target)
        tune = Tune(tune)
        _checknumbers(nevents, seed, runnumber)
        isempty(generatorlist) && throw(ArgumentError("generatorlist can't be empty"))
        _checksplines(splines, code, mix, tune, flux)
        return new(code, mix, flux, tune, abspath(splines), nevents, seed, generatorlist,
                   runnumber)
    end

    # THe splines were checked for `cfg`, and reading a large file takes time: not again
    function GenerationConfig(cfg::GenerationConfig; nevents::Integer = cfg.nevents,
                              seed::Integer = cfg.seed, runnumber::Integer = cfg.runnumber)
        _checknumbers(nevents, seed, runnumber)
        return new(cfg.probe, cfg.target, cfg.flux, cfg.tune, cfg.splines, nevents, seed,
                   cfg.generatorlist, runnumber)
    end
end

# The spline file must be one GENIE will use, and cover everything it will be asked
# for: otherwise gevgen computes the missing cross sections itself (minutes to
# hours), or, above the splines' energies, loops forever without selecting an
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
        if isempty(splines)
            # A single nucleon can have no interaction at all: ν_μ CCQE on ¹H, say
            if nucleus.A == 1 && length(mix) > 1
                @warn "No splines for probe $probe on $target. That's right if it has no " *
                      "such interactions; if it has, GENIE computes them itself, slowly" path
                continue
            end
            throw(ArgumentError("$path has no splines for probe $probe on target " *
                                "$target: GENIE would compute them itself"))
        end
        top = minimum(s -> last(s.energies), splines)
        emax <= top ||
            throw(ArgumentError("the flux reaches $emax GeV, but the splines for target " *
                                "$target stop at $top GeV: above that GENIE can't " *
                                "select an interaction, and loops forever"))
    end
end

"""
    SplineConfig(; probes, targets, tune, emax, seed, nknots = nothing,
                 generatorlist = "Default", inputsplines = nothing,
                 output = "xsec_splines.xml")

Everything `gmkspl` needs to compute cross-section splines; `Cmd(cfg)` gives its
command.

| Keyword | Example | Meaning |
|---|---|---|
| `probes` | `[:numu, :numubar]` | the neutrinos: one, or a list |
| `targets` | `[:O16, :H1]`, `WATER` | the nuclei: one, a list, or those of a [`TargetMix`](@ref) |
| `tune` | `"G18_02a_00_000"` | a [`Tune`](@ref) or its name |
| `emax` | `10` | the splines' highest energy, in GeV |
| `seed` | `42` | the random number seed, from 1 to 2³²−1: **required** |
| `nknots` | `100` | knots per spline; GENIE's default is 15 per decade of energy, and it uses at least 30 |
| `generatorlist` | `"CC"` | which interactions: one of the install's event generator lists |
| `inputsplines` | `"free.xml"` | free-nucleon splines from an earlier run, which speed up nuclear ones |
| `output` | `"xsec.xml"` | the file the splines are written to, in the work folder |

Checked when built: the probes are neutrinos and the targets nuclei, `emax > 0`,
`nknots ≥ 1`, the seed (as for [`GenerationConfig`](@ref)), `output` is a file name
ending in `.xml`, and `inputsplines` were made with `tune`.
"""
struct SplineConfig <: AbstractConfig
    probes::Vector{Int}
    targets::Vector{Int}
    tune::Tune
    emax::Float64
    seed::Int
    nknots::Union{Int,Nothing}
    generatorlist::String
    inputsplines::Union{String,Nothing}
    output::String
    function SplineConfig(; probes, targets, tune, emax::Real, seed::Integer,
                          nknots::Union{Integer,Nothing} = nothing,
                          generatorlist::AbstractString = "Default",
                          inputsplines::Union{AbstractString,Nothing} = nothing,
                          output::AbstractString = "xsec_splines.xml")
        codes = sort!(unique(_neutrino.(_list(probes))))
        nuclei = sort!(unique(_targetcodes(targets)))
        (isempty(codes) || isempty(nuclei)) &&
            throw(ArgumentError("a SplineConfig needs at least one probe and one target"))
        tune = Tune(tune)
        (isfinite(emax) && emax > 0) ||
            throw(ArgumentError("emax must be above zero (GeV), got $emax"))
        _checkseed(seed)
        (nknots === nothing || nknots >= 1) ||
            throw(ArgumentError("nknots must be at least 1, got $nknots"))
        isempty(generatorlist) && throw(ArgumentError("generatorlist can't be empty"))
        (basename(output) == output && endswith(output, ".xml")) ||
            throw(ArgumentError("output must be a file name ending in .xml, got \"$output\""))
        if inputsplines !== nothing
            file = readsplinexml(inputsplines)
            file.tune == tune.name ||
                throw(ArgumentError("the splines in $inputsplines are for tune " *
                                    "$(file.tune), not $tune: GENIE would ignore them"))
            inputsplines = abspath(inputsplines)
        end
        return new(codes, nuclei, tune, emax, seed, nknots, generatorlist, inputsplines,
                   output)
    end
end

"""
    ConvertConfig(events; format = :gst)

What `gntpc` needs to convert GENIE's events to another format; `Cmd(cfg)` gives its
command. `events` is the name of a GHEP event file in the work folder, ending in
`.ghep.root`, or the [`GenerationConfig`](@ref) that writes it there.

| `format` | Writes | Read it with |
|---|---|---|
| `:gst` | `<name>.gst.root`: GENIE's flat summary tree | [`GSTFile`](@ref) |
| `:rootracker` | `<name>.gtrac.root`: the whole event record, as flat arrays | [`RooTrackerFile`](@ref) |
| `:gxml` | `<name>.gxml`: GENIE's XML event format | |
"""
struct ConvertConfig <: AbstractConfig
    events::String
    format::Symbol
    function ConvertConfig(events::AbstractString; format::Symbol = :gst)
        (basename(events) == events && endswith(events, ".ghep.root")) ||
            throw(ArgumentError("events must be the name of a file in the work folder " *
                                "ending in .ghep.root, got \"$events\""))
        haskey(CONVERT_FORMATS, format) ||
            throw(ArgumentError("unknown format :$format; known formats: " *
                                join(sort!(collect(keys(CONVERT_FORMATS))), ", ")))
        return new(events, format)
    end
end

ConvertConfig(cfg::GenerationConfig; format::Symbol = :gst) =
    ConvertConfig(outputfile(cfg); format)

# The formats ConvertConfig knows, and the extensions gntpc gives their files
const CONVERT_FORMATS = Dict(:gst => "gst.root", :rootracker => "gtrac.root",
                             :gxml => "gxml")

"""
    NuGENIE.outputfile(cfg) -> String

The name of the file `cfg`'s program writes in its work folder.
"""
function outputfile end

outputfile(cfg::GenerationConfig) = "gntp.$(cfg.runnumber).ghep.root"
outputfile(cfg::SplineConfig) = cfg.output
outputfile(cfg::ConvertConfig) =
    chopsuffix(cfg.events, "ghep.root") * CONVERT_FORMATS[cfg.format]

"""
    NuGENIE.checkconfig(install, cfg) -> cfg

Checks that the GENIE install `install` can run `cfg`: that it has the tune and event
generator list of a [`GenerationConfig`](@ref) or [`SplineConfig`](@ref). A
[`ConvertConfig`](@ref) has neither. Throws an `ArgumentError` if not.
"""
function checkconfig(install::GENIEInstall, cfg::Union{GenerationConfig,SplineConfig})
    hastune(install, cfg.tune) ||
        throw(ArgumentError("GENIE $(install.version) at $(install.path) has no tune " *
                            "$(cfg.tune)"))
    cfg.generatorlist in install.generatorlists ||
        throw(ArgumentError("GENIE $(install.version) has no event generator list " *
                            "\"$(cfg.generatorlist)\"; it has " *
                            join(install.generatorlists, ", ")))
    return cfg
end

checkconfig(::GENIEInstall, cfg::ConvertConfig) = cfg

# THe numbers of a GenerationConfig
function _checknumbers(nevents, seed, runnumber)
    nevents >= 1 || throw(ArgumentError("nevents must be at least 1, got $nevents"))
    _checkseed(seed)
    runnumber >= 0 || throw(ArgumentError("runnumber can't be negative, got $runnumber"))
end

# A probe's PDG code, if it's a neutrino
function _neutrino(probe)
    code = pdgcode(probe)
    abs(code) in (12, 14, 16) ||
        throw(ArgumentError("the probe must be a neutrino (±12, ±14 or ±16), got $code"))
    return code
end

# A target's PDG code, if it's a nucleus; for a TargetMix, those of its nuclei
function _targetcode(target)
    code = pdgcode(target)
    isnucleus(code) || throw(ArgumentError("a target must be a nucleus, got $code"))
    return code
end

_targetcodes(mix::TargetMix) = [pdgcode(nucleus) for (nucleus, _) in mix]
_targetcodes(targets) = _targetcode.(_list(targets))

# GENIE picks a random seed for 0, and uses only the lowest 32 bits of larger ones
function _checkseed(seed)
    1 <= seed <= typemax(UInt32) ||
        throw(ArgumentError("the seed must be from 1 to $(typemax(UInt32)), got $seed: " *
                            "GENIE picks a random seed for 0, and uses only the lowest " *
                            "32 bits of larger ones"))
end

# One thing, or a list of them, as a list
_list(x::AbstractVector) = x
_list(x) = [x]
