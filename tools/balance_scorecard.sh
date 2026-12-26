#!/usr/bin/env bash
# Runs the balance scorecard and files the result under the current commit.
# Usage: tools/balance_scorecard.sh ["what changed"]
# Set GODOT to your Godot 4.7 program if it isn't called "godot".
set -euo pipefail
cd "$(dirname "$0")/.."
commit="$(git rev-parse --short HEAD)"
# Balance data changed but not committed yet: keep it apart from the commit's own run.
if ! git diff --quiet HEAD -- data features; then commit="$commit+"; fi
exec "${GODOT:-godot}" --headless --path . -s res://tools/balance_scorecard.gd -- "$commit" "$(date +%F)" "${1:-}"
