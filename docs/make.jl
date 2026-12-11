using Documenter
using NuGENIE

# Make `using NuGENIE` implicit in every doctest (```jldoctest blocks in docstrings/pages).
DocMeta.setdocmeta!(NuGENIE, :DocTestSetup, :(using NuGENIE); recursive = true)

makedocs(;
    modules = [NuGENIE],
    authors = "Per Arne Sevle Myhr",
    sitename = "NuGENIE.jl",
    format = Documenter.HTML(;
        canonical = "https://psevle.github.io/NuGENIE.jl",
        edit_link = "main",
    ),
    pages = [
        "Home"          => "index.md",
        "Tutorials"     => ["Cross sections" => "tutorials/cross_sections.md"],
        "API reference" => "api.md",
    ],
)

deploydocs(;
    repo      = "github.com/psevle/NuGENIE.jl",
    devbranch = "main",
)
