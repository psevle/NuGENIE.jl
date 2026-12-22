# Merging spline files into one, spline by spline
#
# GENIE has gspladd for this, but it reads and rewrites every number. Here each spline
# is copied as it is, line by line, so nothing change and big files need no memory.
# It relies on gmkspl's layout: a <spline ...> or </spline> tag has a line of its own.

"""
    NuGENIE.mergesplines(path, output) -> String

Merges the spline files `paths`, as `gmkspl` write them, into the new file `output`, and
returns its path. A spline that is in several files is taken from the first.

Throws an `ArgumentError` if the files are for different tunes, or space their knots
differently (`uselog`).
"""
function mergesplines(paths, output::AbstractString)
    files = readsplinexml.(paths)
    allequal((f.tune, f.uselog) for f in files) ||
        throw(ArgumentError("can't merge splines for different tunes or knot spacings: " *
                            join(unique(f.tune for f in files), ", ")))
    tune, uselog = first(files).tune, first(files).uselog
    done = Set{String}()    # the name of the splines written so far
    open(output, "w") do io
        println(io, "<?xml version=\"1.0\" encoding=\"ISO-8859-1\"?>\n")
        println(io, "<genie_xsec_spline_list version=\"3.00\" uselog=\"", Int(uselog), "\">\n")
        println(io, "  <genie_tune name=\"", tune, "\">\n")
        for path in paths
            _copysplines(io, path, done)
        end
        println(io, " </genie_tune>\n</genie_xsec_spline_list>")
    end
    # Reading it back checks the layout: every spline must be there, and complete
    length(readsplinexml(output).splines) == length(done) ==
        length(unique((s.algorithm, s.key) for f in files for s in f.splines)) ||
        error("merging the spline files went wrong: splines are missing from $output")
    return String(output)
end

# Writes the splines in the file `path` to `io`, but for those whose name is in `done`
function _copysplines(io, path, done)
    copying = false
    for line in eachline(path; keep = true)
        m = match(r"<spline name=\"([^\"]*)\"", line)
        if m !== nothing
            name = String(m[1])
            copying = !(name in done)
            push!(done, name)
        end
        copying && print(io, line)
        occursin("</spline>", line) && (copying = false)
    end
end
