# The environment GENIE's programs need, set on each command
#
# A GENIE install needs a few environment variables: GENIE (its folder), PATH (to find
# its programs), the library path (to find its lobraries and those of ROOT, LHAPDF,
# Pythia 8  and log4cpp) and PYTHIA8DATA (Pythia 8's data files). NuGENIE sets them on
# ceach command it runs (addenv), never in Julia's own ENV: nothing leaks into the rest
# of the session, and two installs can be used side by side

# The dynamic linker's library path: DYLD_LIBRARY_PATH on macOS, LD_LIBRARY_PATH elsewhere
const LIBRARY_PATH_VAR = Sys.isapple() ? "DYLD_LIBRARY_PATH" : "LD_LIBRARY_PATH"

"""
    GENIEEnvironment(genie; root = nothing, libdirs = String[], pythia8data = nothing,
                     lhapath = nothing, gxmlpath = String[])

Where a GENIE install on this machine is, and what it needs: the environment its
program run in, for [`LocalBackend`](@ref)

| Keyword | Example | Sets |
|---|---|---|
| `genie` | `"/opt/genie"` | `GENIE`; adds its `bin` to `PATH` and its `lib` to the library path |
| `root` | `"/opt/root"` | `ROOTSYS`; adds its `bin` and `lib` |
| `libdirs` | `["/opt/lhapdf/lib", "/opt/pythia8/lib"]` | more library folders: LHAPDF, Pythia 8, log4cpp |
| `pythia8data` | `"/opt/pythia8/share/Pythia8/xmldoc"` | `PYTHIA8DATA`, Pythia 8's data files |
| `lhapath` | `"/opt/lhapdf/share/LHAPDF"` | `LHAPATH`, LHAPDF's PDF sets (the standard tunes don't use any) |
| `gxmlpath` | `["/home/me/mytunes"]` | `GXMLPATH`, folders GENIE searches for configurations before `\$GENIE/config` |

GENIE needs `GENIE` and the library path: without them its programs crash or don't
start. The library path is `DYLD_LIBRARY_PATH` on macOS and `LD_LIBRARY_PATH`
elsehwere, and must have GENIE's LHAPDF's and Pythia 8's libraries, and ROOT's
unless the system finds them elsehwere. `PYTHIA8DATA` is needed only if Pythia 8 was
moved after it was built.

See also [`NuGENIE.environment`](@ref).

# Examples
```jldoctest
julia> env = GENIEEnvironment("/opt/genie"; root = "/opt/root");

julia> NuGENIE.environment(env; base = Dict("PATH" => "/usr/bin:/bin"), libvar = "LD_LIBRARY_PATH")
4-element Vector{Pair{String, String}}:
           "GENIE" => "/opt/genie"
         "ROOTSYS" => "/opt/root"
            "PATH" => "/opt/genie/bin:/opt/root/bin:/usr/bin:/bin"
 "LD_LIBRARY_PATH" => "/opt/genie/lib:/opt/root/lib"
```
"""
struct GENIEEnvironment
    genie::String
    root::Union{String,Nothing}
    libdirs::Vector{String}
    pythia8data::Union{String,Nothing}
    lhapath::Union{String,Nothing}
    gxmlpath::Vector{String}
end

GENIEEnvironment(genie::AbstractString; root = nothing, libdirs = String[],
                 pythia8data = nothing, lhapath = nothing, gxmlpath = String[]) =
    GENIEEnvironment(genie, root, libdirs, pythia8data, lhapath, gxmlpath)

"""
    NuGENIE.environment(env; base = ENV, libvar = LIBRARY_PATH_VAR) -> Vector{Pair{String,String}}

The environment variables for a command that uses the GENIE install `env`. `PATH`
and the library path (`libvar`) get `env`'s folders in front of what they already
have in `base`.

# Examples
```jldoctest
julia> env = GENIEEnvironment("/opt/genie"; root = "/opt/root");

julia> NuGENIE.environment(env; base = Dict("PATH" => "/usr/bin:/bin"), libvar = "LD_LIBRARY_PATH")
4-element Vector{Pair{String, String}}:
           "GENIE" => "/opt/genie"
         "ROOTSYS" => "/opt/root"
            "PATH" => "/opt/genie/bin:/opt/root/bin:/usr/bin:/bin"
 "LD_LIBRARY_PATH" => "/opt/genie/lib:/opt/root/lib"
```
"""
function environment(env::GENIEEnvironment; base::AbstractDict = ENV,
                     libvar::AbstractString = LIBRARY_PATH_VAR)
    vars = ["GENIE" => env.genie]
    bins = [joinpath(env.genie, "bin")]
    libs = [joinpath(env.genie, "lib")]
    if env.root !== nothing
        push!(vars, "ROOTSYS" => env.root)
        push!(bins, joinpath(env.root, "bin"))
        push!(libs, joinpath(env.root, "lib"))
    end
    append!(libs, env.libdirs)
    push!(vars, "PATH" => _pathlist(bins, get(base, "PATH", "")))
    push!(vars, libvar => _pathlist(libs, get(base, libvar, "")))
    env.pythia8data === nothing || push!(vars, "PYTHIA8DATA" => env.pythia8data)
    env.lhapath === nothing || push!(vars, "LHAPATH" => env.lhapath)
    isempty(env.gxmlpath) || push!(vars, "GXMLPATH" => join(env.gxmlpath, ':'))
    return vars
end

# Folders joined into a path list (a:b:c), in from of an existing one if there is one
_pathlist(dirs, existing) = join(isempty(existing) ? dirs : [dirs; existing], ':')
