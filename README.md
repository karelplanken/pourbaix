# Pourbaix Diagram Generator

Generate Pourbaix diagrams for single- or multi-element systems in water, using
[pymatgen](https://pymatgen.org/) ([A Robust, Open-Source Python Library for Materials
Analysis. Computational Materials Science, 2013, 68,
314–319.](https://doi.org/10.1016/j.commatsci.2012.10.028)) and data from the [Materials
Project](https://next-gen.materialsproject.org/) API.

This project started as my first exploration of pymatgen, which also makes it a good
starting point if you're taking your first steps with the package.

## Background

I built this tool while working in applied electrochemistry research at Fontys University
of Applied Sciences, where it was and still is used in water electrolysis (PEM/LAWE/AEM)
and carbon dioxide electroreduction (CO2ER) projects funded by among others [SIA RAAK-PRO
(ALMA)](https://regieorgaan-sia.nl/praktijkgericht-onderzoek/uitgelichte-projecten/pionieren-als-lint-lector/)
and
[RELEASE](https://smartport.nl/project/release-reversible-large-scale-energy-storage/).

The diagrams created with this tool are used to visualize the thermodynamic stability of
various species in aqueous solutions as a function of pH and potential. They are
particularly useful for understanding the behavior of metals and their oxides in
different electrochemical environments, which is crucial for designing and optimizing
electrochemical processes. The diagrams are used in presentations and educational
materials to teach and communicate complex electrochemical concepts in a clear and
intuitive manner.

## Getting started

Requires [uv](https://docs.astral.sh/uv/) and [just](https://just.systems/).

1. Clone the repository and install the dependencies:

   ```bash
   git clone https://github.com/karelplanken/pourbaix.git
   cd pourbaix
   just install
   ```

2. Get a Materials Project API key at <https://next-gen.materialsproject.org/api> and put
   it in a `.env` file in the repository root (`.env` is git-ignored):

   ```bash
   MP_API_KEY=<your-api-key>
   ```

3. Enter the element(s) of your choice in `main()` in `src/pourbaix/__main__.py`:

   ```python
   def main() -> int:
       ...
       compounds: list[str] = ['Fe', 'Ni']
       ...
   ```

4. Generate the diagram, running from the repository root:

   ```bash
   uv run pourbaix
   ```

   Entries are fetched from the Materials Project API only if they aren't already cached
   in `pourbaix-entries/`. The diagram is shown on screen and saved as
   `pourbaix-diagrams/<elements>.png`.

See the docstrings in `src/pourbaix/__main__.py` for details on the available functions.

## Sample Pourbaix diagrams

The 📁 `pourbaix-diagrams` directory contains pre-generated Pourbaix diagrams. Below is
an example:

![Pourbaix diagram for Nickel](/pourbaix-diagrams/Ni.png) Figure: Pourbaix diagram for
Nickel

## Pourbaix entries

The 📁 `pourbaix-entries` directory contains Pourbaix entries for various elements, saved
as JSON files. Feel free to add your own entries.

## Development

### Tooling

`codespell` and `prek` install via `just install`. The secret scanner,
[`betterleaks`](https://github.com/betterleaks/betterleaks), needs no
install: prek builds it from the `rev` pinned in `prek.toml` the first
time its hook runs (downloading Go too if you don't have it), and keeps
it in its cache for every project on that `rev`.


If you use VS Code, install the Python extension alongside the Ruff extension — otherwise
Ruff-in-editor can silently fall back to a PATH/bundled binary instead of the
`uv.lock`-pinned one in your venv.

### Git hooks

First time, right after generating the project:

```bash
just install                  # if you haven't yet
git init -b main
git add -A
git commit -m "chore: generate project from template"
just install-hooks            # installs prek's git hook shims (see prek.toml)
```

Commit the generated files on `main` *before* installing the hooks: once
they're installed, commits on `main` are blocked and all work happens on
branches. In a fresh clone, only `just install` and `just install-hooks`
are needed.

Adding a remote, now or later, is the same either way; the first push of
`main` to an empty remote passes the hooks:

```bash
git remote add origin <url>
git push -u origin main
```

Or, with the GitHub CLI installed: `gh repo create --source . --push`.

The hooks run formatting, type checks, complexity checks, generic file
hygiene, spell checking and secret scanning before each commit; commit
messages are checked against [Conventional Commits](https://www.conventionalcommits.org/)
(commitizen) as you commit, and again for every pushed commit.

Every push also runs `just check` on the whole project, tests included,
whichever files changed, and checks the branch name:
`<type>/<kebab-description>` or
`<type>/<issue-number>-<kebab-description>`, with type one of `feat`
`fix` `docs` `style` `refactor` `perf` `test` `build` `ci` `chore`
`revert` (the commit types) or `hotfix` `release`, lowercase, digits and
hyphens only (e.g. `feat/csv-export`, `fix/12-empty-input`). `main` is
exempt.

To skip one hook for a single command, name it in `SKIP`, e.g.
`SKIP=check git push` to push unfinished work, or
`SKIP=check-branch-name git push` for an exploratory branch;
`--no-verify` skips all of them.

The hooks only check commits made in your local repository. Commits that
GitHub (or another host) creates, like a squash merge, never pass through
them: with squash merging, the **PR title becomes the commit subject on
`main`**, so PR titles must follow Conventional Commits too
(`feat: add CSV export`). To make GitHub always use the PR title, set
Settings → General → Pull Requests → **Allow squash merging** → default
commit message to **Pull request title** (or **Pull request title and
description**). With **Default message**, GitHub's default, a PR with a
single commit lands as that commit's message instead, so the title you
reviewed isn't what ends up on `main`. With the GitHub CLI, the same setting is
`gh api -X PATCH repos/OWNER/REPO -f squash_merge_commit_title=PR_TITLE -f squash_merge_commit_message=PR_BODY`.
Outside a push, `just check-commits` checks only your commits that aren't
on the remote yet (`origin/HEAD..HEAD`), so a bad commit already on
`main` doesn't fail it. To fix one, see "git and GitHub" in the template's
[tooling gotchas](https://github.com/karelplanken/python-project-templates/blob/main/docs/tooling-gotchas.md).

### Dev commands

```
just format                 # ruff check --fix + ruff format
just check-format           # ruff format --check (non-mutating)
just check-types            # mypy
just check-complexity       # complexipy
just check-spelling         # codespell
just check-secrets          # betterleaks, staged changes only — run before committing
just check-secrets-history  # betterleaks, every commit in the git history
just test                   # pytest (tests + doctests) + coverage
just check                  # format + types + complexity + spelling + test bundle
```

`check-secrets` is deliberately not part of the `just check` bundle — it only makes sense
once something's staged. Run it (or rely on the `install-hooks` git hook) before every
commit.

`codespell`, like `ruff`/`mypy`/`complexipy`, is a venv dependency — its
pre-commit hook just runs `just check-spelling`, so there's a single pin
(`pyproject.toml`) and nothing to drift. `betterleaks` isn't a Python
package, but it has a single pin too: its `rev` in `prek.toml`, which
prek builds it from. Bump it with `prek autoupdate`, and check that it
picked a release rather than a pre-release (`-rc`) tag.

## Contributing

If you have suggestions, improvements, or bug reports, please feel free to open an issue
or submit a pull request. Your contributions are highly appreciated!

## License

This project is licensed under the MIT License. See [LICENSE](LICENSE).

Happy Pourbaix diagram generating! 🧪📊
