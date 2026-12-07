# Reading GENIE cross-section spline files (XML, or gzipped XML), as written by
# gmkspl. The file is read as a stream, node by node, so even files of hundreds
# of MB are never held in memory as a whole tree. Layout (GENIE 3):
# 
#   <genie_xsec_spline_list version="3.00" uselog="1">
#     <genie_tune name="G18_02a_00_000">
#       <spline name="<algorithm>/<config>/<interaction>" nknots="30">
#         <knot> <E> 0.01 </E> <xsec> 0.0 </xsec> </knot>
#         ...
# 
# Energies are in GeV and cross sections in GeV⁻² (natural units), per nucleus.

"""
    SplineRecord

One spline exactly as stored in a GENIE XML file.

| Field | Type | Meaning |
|---|---|---|
| `algorithm` | `String` | GENIE algorithm and configuration, e.g. `"genie::LwlynSmithQELCCPXSec/Dipole"` |
| `key` | [`InteractionKey`](@ref) | the interaction |
| `energies` | `Vector{Float64}` | knot energies in GeV, strictly increasing |
| `xsecs` | `Vector{Float64}` | knot cross sections in GeV⁻² (natural units), per nucleus |
"""
struct SplineRecord
    algorithm::String
    key::InteractionKey
    energies::Vector{Float64}
    xsecs::Vector{Float64}
end

function Base.show(io::IO, r::SplineRecord)
    print(io, "SplineRecord(", r.algorithm, ", ", interactionstring(r.key), ", ",
          length(r.energies), " knots)")
end

"""
    SplineFile

The contents of a GENIE spline file, as returned by [`readsplinexml`](@ref)

| Field | Type | Meaning |
|---|---|---|
| `path` | `String` | the file that was read |
| `version` | `String` | GENIE's file-format version, e.g. `"3.00"` |
| `tune` | `String` | the tune, e.g. `"G18_02a_00_000"` (`""` if the file has none) |
| `uselog` | `Bool` | `true` if the knots are spaced logarithmically in energy |
| `splines` | `Vector{SplineRecord}` | the splines, in file order |
"""
struct SplineFile
    path::String
    version::String
    tune::String
    uselog::Bool
    splines::Vector{SplineRecord}
end

function Base.show(io::IO, f::SplineFile)
    print(io, "SplineFile(\"", basename(f.path), "\", tune = ", f.tune, ", ",
          length(f.splines), " splines)")
end

"""
    readsplinexml(path) -> SplineFile

Read a GENIE cross-section spline file (`.xml`, or gzipped `.xml.gz`) as written
by `gmkspl`. Values are returned exactly as stored: energies in GeV, cross sections
in GeV⁻² per nucleus (see [`to_1e38cm2`](@ref)).

Throws an `ArgumentError` if the file doesn't exist, or if a spline's knots are
inconsistent (count differs from `nknots`, or energies not strictly increasing).

# Examples
```jldoctest
julia> f = readsplinexml(pkgdir(NuGENIE, "test", "fixtures", "xsec_O16_CCQE_tiny.xml"))
SplineFile("xsec_O16_CCQE_tiny.xml", tune = G18_02a_00_000, 2 splines)

julia> f.splines[2]
SplineRecord(genie::LwlynSmithQELCCPXSec/Dipole, nu:14;tgt:1000080160;N:2112;proc:Weak[CC],QES;, 30 knots)
```
"""
function readsplinexml(path::AbstractString)
    isfile(path) || throw(ArgumentError("spline file not found: $path"))

    version, tune, uselog = "", "", false
    splines = SplineRecord[]
    # The spline being read right now
    name, nknots = "", 0
    energies, xsecs = Float64[], Float64[]
    
    reader = open(EzXML.StreamReader, path)
    try
        for nodetype in reader
            if nodetype == EzXML.READER_ELEMENT
                tag = EzXML.nodename(reader)
                if tag == "genie_xsec_spline_list"
                    version = reader["version"]
                    uselog = reader["uselog"] == "1"
                elseif tag == "genie_tune"
                    tune = reader["name"]
                elseif tag == "spline"
                    name = reader["name"]
                    nknots = parse(Int, reader["nknots"])
                    energies, xsecs = Float64[], Float64[]  # new arrays for each spline
                elseif tag == "E"
                    push!(energies, parse(Float64, EzXML.nodecontent(reader)))
                elseif tag == "xsec"
                    push!(xsecs, parse(Float64, EzXML.nodecontent(reader)))
                end
            elseif nodetype == EzXML.READER_END_ELEMENT && EzXML.nodename(reader) == "spline"
                push!(splines, _splinerecord(name, nknots, energies, xsecs))
            end
        end
    finally
        close(reader)
    end
    return SplineFile(String(path), version, tune, uselog, splines)
end

# Check one spline's knots and turn it into a SplineRecord
function _splinerecord(name, nknots, energies, xsecs)
    length(energies) == length(xsecs) == nknots || throw(ArgumentError(
        "spline \"$name\": nknots = $nknots, but read $(length(energies)) energies " *
        "and $(length(xsecs)) cross sections"))
    all(diff(energies) .> 0) ||
        throw(ArgumentError("spline \"$name\": knot energies are not strictly increasing"))
    algorithm, interaction = _split_spline_name(name)
    return SplineRecord(algorithm, parse(InteractionKey, interaction), energies, xsecs)
end
