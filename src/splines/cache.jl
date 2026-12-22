# The spline cache: computed splines are kept, and found again by what they are
#
# Splines take minutes to days to compute, so each result is kept. Its key is a hash
# of everything that decides the cross sections: the same request finds the same
# file, and any change gives another key. Each entry is a folder named by its key:
#
#   <cache folder>/<key>/splines.xml        what gmkspl wrote
#   <cache folder>/<key>/manifest.toml      what it is, readable by users

const CACHE_SPLINES = "splines.xml"
const CACHE_MANIFEST = "manifest.toml"

"""
    NuGENIE.cachedir() -> String

The folder of the spline cache. It belongs ot NuGENIE (a Scratch.jl folder in
`~./julia/scratchspaces`), and is made the first time it's needed
"""
cachedir() = @get_scratch!("splines")

"""
    NuGENIE.cachekey(cfg::SplineConfig, version::VersionNumber) -> String

The name of `cfg`'s splines in the cache, when made by GENIE `version`: a SHA-256
hash of the GENIE version, tune, generator list, probes, targets, highest energy,
number of knots, seed and the contents of any input splines. The output file's name
isn't part of it: it doesn't change the splines.

The seed is, because `gmkspl` draws random numbers: for ν_μ CCQE on ¹⁶O, two seeds
gave cross sections that differed by up to 3%, and by 7% near threshold.
"""
function cachekey(cfg::SplineConfig, version::VersionNumber)
    lines = ["$name = $value" for (name, value) in _identity(cfg, version)]
    return bytes2hex(sha256(join(lines, '\n')))
end

"""
    NuGENIE.findsplines(cfg::SplineConfig, version::VersionNumber; dir = cachedir())

The path of `cfg`'s spline in the cache, or `nothing` if they aren't there. An entry
that is incomplete, or whose splines have changed since they were stored, gives a
warning adn `nothing`.
"""
function findsplines(cfg::SplineConfig, version::VersionNumber;
                     dir::AbstractString = cachedir())
    entry = joinpath(dir, cachekey(cfg, version))
    isdir(entry) || return nothing
    path = joinpath(entry, CACHE_SPLINES)
    manifestpath = joinpath(entry, CACHE_MANIFEST)
    if isfile(path) && isfile(manifestpath)
        manifest = TOML.tryparsefile(manifestpath)
        # tryparsefile return an error, instead of throwing it, if it isn't TOML
        if manifest isa AbstractDict && get(manifest, "sha256", "") == _filehash(path)
            return path
        end
    end
    @warn "Ignoring a damaged entry in the spline cache" entry
    return nothing
end

"""
    NuGENIE.storesplines(path, cfg::SplineConfig, version::VersionNumber; dir = cachedir())

Copies the splin file `path`, made form `cfg` by GENIE `version`, into the cahce with
its manifest, and returns the copy's path. Replaces an entry with the sama key.

Throws an `ArgumentError` if the file has no splines, or splines for another tune.
"""
function storesplines(path::AbstractString, cfg::SplineConfig, version::VersionNumber;
                      dir::AbstractString = cachedir())
    file = readsplinexml(path)
    file.tune == cfg.tune.name ||
        throw(ArgumentError("the splines in $path are for tune $(file.tune), not $(cfg.tune)"))
    isempty(file.splines) && throw(ArgumentError("there are no splines in $path"))

    # Made in a temporary folder, and move into place with complete: an interruption
    # can't leave half an entry
    entry = joinpath(dir, cachekey(cfg, version))
    mktempdir(mkpath(dir)) do tmp
        new = mkdir(joinpath(tmp, "entry"))
        copied = cp(path, joinpath(new, CACHE_SPLINES))
        manifest = Dict{String,Any}(_identity(cfg, version))
        manifest["sha256"] = _filehash(copied)
        manifest["created"] = now(UTC)
        open(io -> TOML.print(io, manifest; sorted = true), joinpath(new, CACHE_MANIFEST), "w")
        mv(new, entry; force = true)
    end
    return joinpath(entry, CACHE_SPLINES)
end

# Evverything that decides the cross sections, as text. Changing a name, a value's
# format or the order changes every key, and so empties the cache.
function _identity(cfg::SplineConfig, version::VersionNumber)
    return ["genie" => string(version),
            "tune" => cfg.tune.name,
            "generatorlist" => cfg.generatorlist,
            "probes" => join(cfg.probes, ','),
            "targets" => join(cfg.targets, ','),
            "emax" => string(cfg.emax),
            "nknots" => cfg.nknots === nothing ? "default" : string(cfg.nknots),
            "seed" => string(cfg.seed),
            "inputsplines" => cfg.inputsplines === nothing ? "none" : _filehash(cfg.inputsplines)]
end

# The SHA-256 hash of a file's contents, read piece by piece
_filehash(path) = bytes2hex(open(sha256, path))
