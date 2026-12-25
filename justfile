set dotenv-load := true

# Show which justfile is in use and list its recipes. First recipe, so a
# bare `just` runs it; the path guards against running a parent project's
# recipes from a folder without its own justfile.
[private]
default:
    @echo "Using {{ justfile() }}"
    @just --list

# Python environment ------------------------------------------------------------------

# Install from the lockfile.
install:
    uv sync --all-extras --all-groups

# Refresh the lockfile and sync (use when you intentionally want newer deps).
upgrade:
    uv lock --upgrade
    uv sync --all-extras --all-groups

# Git hooks -----------------------------------------------------------------------------

# Needs a git repo with the first commit already on main: see "Git hooks" in
# README.md. Fails rather than running `git init` itself.
# Install prek's git hook shims (reads hook types from prek.toml).
install-hooks:
    @git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { \
        echo 'error: not a git repository. Run `git init` and commit the generated' >&2; \
        echo 'files on main first, then `just install-hooks`: see "Git hooks" in README.md.' >&2; \
        exit 1; }
    uv run --frozen prek install

# Checks a commit message against Conventional Commits (prek: commit-msg).
check-commit-msg file:
    uv run --frozen cz check --allow-abort --commit-msg-file "{{ file }}"

# On a push: the pushed commits. The first push to an empty remote holds the
# root commit, so prek sets no FROM ref: then every commit reachable from the
# pushed ref is checked. Outside a push: origin/HEAD..HEAD, since commits
# already on the remote (e.g. squash merges GitHub made) are past fixing
# with a push; all of HEAD's history only without origin/HEAD. git creates
# origin/HEAD on clone or the first fetch, or: git remote set-head origin --auto
# Checks the messages of the commits being pushed (prek: pre-push).
check-commits:
    #!/usr/bin/env bash
    set -euo pipefail
    if [ -n "${PRE_COMMIT_TO_REF:-}" ]; then
        to="$PRE_COMMIT_TO_REF"
        if [ -n "${PRE_COMMIT_FROM_REF:-}" ]; then
            uv run --frozen cz check --rev-range "$PRE_COMMIT_FROM_REF..$to"
        else
            uv run --frozen cz check --rev-range "$to"
        fi
        exit 0
    fi
    if git rev-parse -q --verify origin/HEAD >/dev/null; then
        range="origin/HEAD..HEAD"
    else
        range="HEAD"
    fi
    # cz fails on an empty range ("No commit found"), e.g. on an up-to-date main.
    if [ "$(git rev-list --count "$range")" -eq 0 ]; then
        echo "No commits to check in $range."
        exit 0
    fi
    echo "Checking $range"
    uv run --frozen cz check --rev-range "$range"

# Convention: <type>/<kebab-description> or
# <type>/<issue-number>-<kebab-description>, type being a Conventional Commits
# type, hotfix or release; `main` and tags are exempt. Skip it for one push
# with: SKIP=check-branch-name git push
# Outside a push, checks the current branch.
# Checks the name of the branch being pushed (prek: pre-push).
check-branch-name:
    #!/usr/bin/env bash
    set -euo pipefail
    ref="${PRE_COMMIT_REMOTE_BRANCH:-$(git symbolic-ref -q HEAD || true)}"
    case "$ref" in
        refs/heads/*) branch="${ref#refs/heads/}" ;;
        *) exit 0 ;;  # a tag, or a detached HEAD outside a push
    esac
    [ "$branch" = main ] && exit 0
    types='feat|fix|docs|style|refactor|perf|test|build|ci|chore|revert|hotfix|release'
    if [[ ! "$branch" =~ ^($types)/[a-z0-9]+(-[a-z0-9]+)*$ ]]; then
        echo "Branch name '$branch' doesn't follow the convention:" >&2
        echo "  <type>/<kebab-description>  or  <type>/<issue-number>-<kebab-description>" >&2
        echo "  type: ${types//|/, }; lowercase, digits and hyphens only." >&2
        echo "Rename it with: git branch -m <new-name>" >&2
        echo "Or skip this check once: SKIP=check-branch-name git push" >&2
        exit 1
    fi

# Template ------------------------------------------------------------------------------

# Show which template version this project was generated from or last updated to.
template-version:
    @if [ ! -f .copier-answers.yml ]; then \
        echo "template version: none (no .copier-answers.yml)"; \
    else \
        awk '/^_commit:/ {print "template version: " $2; found = 1} \
            END {if (!found) print "template version: unknown (no _commit in .copier-answers.yml)"}' \
            .copier-answers.yml; \
    fi

# Code quality ------------------------------------------------------------------------
format *paths=".":
    uv run --frozen ruff check --fix {{ paths }}
    uv run --frozen ruff format {{ paths }}

check-ruff *paths=".":
    uv run --frozen ruff check {{ paths }}

# Non-mutating — fails if `just format` would change something.
check-format *paths=".":
    uv run --frozen ruff format --check {{ paths }}

check-types *paths=".":
    uv run --frozen mypy {{ paths }}

check-complexity *paths=".":
    uv run --frozen complexipy {{ paths }}

check-spelling *paths=".":
    uv run --frozen codespell {{ paths }}

# Fast check of what you're about to commit - run this routinely.
check-secrets:
    uv run --frozen prek run betterleaks

# Slower full commit-history audit - run occasionally, or before making a repo public.
check-secrets-history:
    uv run --frozen prek run betterleaks-history --hook-stage manual

# Test --------------------------------------------------------------------------------
# "." (what `just check` passes) means the whole project, so it's dropped:
# pytest then uses testpaths from pyproject.toml, which an explicit path skips.
# Runs the tests and doctests, with coverage.
test target="":
    uv run --frozen pytest {{ if target == "." { "" } else { target } }} --cov --cov-report=term-missing

# Convenience bundle without test
check-no-test *paths=".": (check-ruff paths) (check-format paths) (check-types paths) (check-complexity paths) (check-spelling paths)
    @echo "format + types + complexity + spelling OK"

# Convenience bundle: what you'd run before committing.
check *paths=".": (check-ruff paths) (check-format paths) (check-types paths) (check-complexity paths) (check-spelling paths) (test paths)
    @echo "format + types + complexity + spelling + tests OK"

# Project specific commands -----------------------------------------------------------

# One-off sanity check, not for routine use--------------------------------------------
check-types-verify:
    @uv run mypy -vv . 2>&1 | grep -E "Config File|'strict_equality'|'disallow_untyped_defs'"
