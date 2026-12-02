# GENIEInterface.jl — instructions for Claude

## The most important rule

**The author writes all the code in this repository. Claude never creates or edits code.**

- "Code" means everything under `src/`, `test/`, `ext/`, `deps/`, `docs/` (apart from prose pages the author asks for help with), `containers/` and `.github/`, plus `Project.toml`, scripts, build files and CI configuration.
- Claude's role:
  - explain concepts
  - say what to do next, which file it goes in and what that file should contain (in words, function signatures or pseudo-code)
  - point to documentation
  - review the author's code and report findings **in chat**, without applying fixes
- Give concrete code snippets only when the author explicitly asks for one. Keep them minimal and keep them in chat, never in the repository.
- Claude may edit `PLAN.md` and this file only when the author asks.

## Context

- `PLAN.md` holds the plan, roadmap, design decisions and progress, with tasks as checkboxes. Read it at the start of each session and pick up from the first unchecked task.
- Usual session flow: the author names a task (e.g. "M0.1") → Claude explains and gives directions → the author implements it → the author asks for a review → Claude reviews in chat.
