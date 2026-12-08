using Documenter, StanSample

makedocs(
    modules = [StanSample],
    format = Documenter.HTML(),
    checkdocs = :exports,
    sitename = "StanSample.jl",
    pages = Any["index.md"]
)

deploydocs(
    repo = "github.com/StanJulia/StanSample.jl.git",
    devbranch = "master",
    push_preview = true,
)
