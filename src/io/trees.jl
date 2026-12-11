# GENIE output files that hold one flat ROOT tree, one row per event, read lazily
# through UnROOT.jl: GSTFile (gst.jl) and RooTrackerFile (rootracker.jl).
#
# Each subtype has the same three fields, and everything in this file works for
# all of them:
#   path::String                the file
#   tree::UnROOT.LazyTree       the tree; a branch is read the first time it is used
#   branches::Vector{Symbol}    the branch names, in file order

abstract type AbstractTreeFile end

# Open the tree `name` of the ROOT file at `path`, with the branches `selection`
# (as for UnROOT.LazyTree; `nothing` for all of them). Returns the tree and its
# branch names in file order.
function _opentree(path::AbstractString, name::AbstractString, selection)
    file = UnROOT.ROOTFile(path)
    haskey(file, name) || throw(ArgumentError(
        "no tree \"$name\" in $path; it has: $(join(keys(file), ", "))"))
    infile = keys(file[name])               # all branch names, in file order
    tree = UnROOT.LazyTree(file, name, something(selection, infile))
    # UnROOT orders the branches its own way; keep the order of the file instead
    loaded = propertynames(tree)
    inorder = [Symbol(b) for b in infile if Symbol(b) in loaded]
    return tree, inorder
end

# file.Ev gives a branch: getproperty is redefined for that, so inside these methods
# the struct's own fields are reached with getfield instead.
Base.getproperty(file::AbstractTreeFile, name::Symbol) =
    getproperty(getfield(file, :tree), name)
Base.propertynames(file::AbstractTreeFile) = getfield(file, :branches)

Base.length(file::AbstractTreeFile) = length(getfield(file, :tree))
Base.getindex(file::AbstractTreeFile, i::Integer) = getfield(file, :tree)[i]
Base.iterate(file::AbstractTreeFile, state...) = iterate(getfield(file, :tree), state...)

function Base.show(io::IO, file::AbstractTreeFile)
    print(io, nameof(typeof(file)), "(\"", basename(getfield(file, :path)), "\", ",
          length(file), " events, ", length(getfield(file, :branches)), " branches)")
end

# Tables.jl: a table with column access, so DataFrame(file) and other sinks work
Tables.istable(::Type{<:AbstractTreeFile}) = true
Tables.columnaccess(::Type{<:AbstractTreeFile}) = true

function Tables.columns(file::AbstractTreeFile)
    columns = Tables.columns(getfield(file, :tree))     # a NamedTuple, in UnROOT's order
    return columns[Tuple(getfield(file, :branches))]    # the same columns, in file order
end
