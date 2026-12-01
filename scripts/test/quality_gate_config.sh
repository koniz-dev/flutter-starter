#!/usr/bin/env bash
# Shared total line coverage floor for the full CI gate and local --ci audit.
# Per-layer targets remain in .github/workflows/coverage.yml.
# Consumers read this constant after sourcing the module.
# shellcheck disable=SC2034
readonly COVERAGE_MIN_TOTAL=94
