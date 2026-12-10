# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project status

This repository is at its initial stage: the only tracked file besides this one is a placeholder `README.md`. There is no source code, package manifest, build system, linter, or test setup yet, so there are no build/lint/test commands to run.

Feature work happens on `feat/*` branches (current: `feat/initialize-trans-extension`); `main` is the base branch for PRs.

When the project scaffolding is added (e.g. a `package.json`, extension manifest, or build config), update this file with:
- The commands to build, lint, run the full test suite, and run a single test.
- The high-level architecture (entry points, how components communicate, where state lives).
