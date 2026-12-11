# GENIE tunes, named like G18_02a_00_000 (GENIE's TuneId, Framework/Utils/TuneId.h)
#
#   G18_02a  _  00  _  000
#   CMC         PP     xxx
#
# - CMC: the comprehensive model configuration, i.e. which physics models are used:
#   a prefix (G), a year (18) and a model id (02a)
# - PP: the tuned parameter set; "00" means none, the CMC as it is
# - xxx: the data set the parameters were fitted to
#
# GENIE looks for a tune in its config folders ($GXMLPATH first, then $GENIE/config):
# config/<CMC>/ must exist, and unless PP is "00", so must config/<CMC>/<name>/.
#
# GENIE's own pattern (TuneId::Decode), except that it ends in \z ("very end")
# instead of $, because $ also accepts a trailing newline: "G18_02a_00_000\n"
const TUNE_REGEX = r"^([A-Za-z]+)(\d{2})_(\d{2})([a-z])_([a-z0-9]{2})_([a-z0-9]{3})\z"

"""
    Tune(name)

A GENIE tune, such as `"G18_02a_00_000"` or `"AR23_20i_00_000"`. The name is checked
against GENIE's pattern, so every `Tune` is well formed. Whether a GENIE install
actually has the tune is a separate question, for the install.

| Field | Example | Meaning |
|---|---|---|
| `name` | `"G18_10a_02_11b"` | the full name, as given to GENIE's `--tune` |
| `cmc` | `"G18_10a"` | comprehensive model configuration: which physics models are used |
| `tunedparams` | `"02"` | tuned parameter set; `"00"` means none |
| `fitdata` | `"11b"` | the data set the parameters were fitted to |

A `Tune` prints as its name, so it can go straight into a command.

See also [`istuned`](@ref).

# Examples
```jldoctest
julia> tune = Tune("G18_10a_02_11b")
Tune("G18_10a_02_11b")

julia> tune.cmc, istuned(tune)
("G18_10a", true)

julia> `gevgen --tune \$tune`
`gevgen --tune G18_10a_02_11b`
```
"""
struct Tune
    name::String
    cmc::String
    tunedparams::String
    fitdata::String

    # Inner constructor: the only way to make a Tune, so every Tune has a valid name.
    function Tune(name::AbstractString)
        m = match(TUNE_REGEX, name)
        m === nothing && throw(ArgumentError(
            "invalid tune name \"$name\": expected a name like G18_02a_00_000"))
        prefix, year, major, minor, tunedparams, fitdata = m.captures
        return new(name, "$(prefix)$(year)_$(major)$(minor)", tunedparams, fitdata)
    end
end

# So functions can take a name or a Tune: Tune(x) works for both
Tune(tune::Tune) = tune

"""
    istuned(tune) -> Bool

Whether `tune` has tuned parameters, i.e. its tuned parameter set isn't `"00"`.
An untuned tune such as `G18_02a_00_000` is its model configuration as it is.

# Examples
```jldoctest
julia> istuned(Tune("G18_02a_00_000")), istuned(Tune("G18_02a_02_11b"))
(false, true)
```
"""
istuned(tune::Tune) = tune.tunedparams != "00"

# print gives the bare name: used by string(tune), "$tune", and `cmd $tune`.
# show gives the form you'd type to make it, used by the REPL and repr(tune).
Base.print(io::IO, tune::Tune) = print(io, tune.name)
Base.show(io::IO, tune::Tune) = print(io, "Tune(", repr(tune.name), ")")
