#!/usr/bin/env bash
# CLI integration tests for azd
set -euo pipefail

PASS=0
FAIL=0
AZDART="$(dirname "$0")/../../cli/azd"

red()   { echo -e "\033[0;31m$*\033[0m"; }
green() { echo -e "\033[0;32m$*\033[0m"; }

assert_ok() {
  local desc="$1"; shift
  if "$@" >/dev/null 2>&1; then
    green "  PASS  $desc"
    ((PASS++))
  else
    red   "  FAIL  $desc"
    ((FAIL++))
  fi
}

assert_fail() {
  local desc="$1"; shift
  if ! "$@" >/dev/null 2>&1; then
    green "  PASS  $desc"
    ((PASS++))
  else
    red   "  FAIL  $desc (expected failure)"
    ((FAIL++))
  fi
}

assert_output_contains() {
  local desc="$1"
  local pattern="$2"
  shift 2
  local output
  output=$("$@" 2>&1) || true
  if echo "$output" | grep -q "$pattern"; then
    green "  PASS  $desc"
    ((PASS++))
  else
    red   "  FAIL  $desc (pattern '$pattern' not found)"
    ((FAIL++))
  fi
}

echo ""
echo "=== Azdart CLI Tests ==="
echo ""

# --- Help and version ---
echo "-- Basic commands --"
assert_output_contains "azd --help shows usage"      "USAGE"        "$AZDART" --help
assert_output_contains "azd version shows version"    "azdart"    "$AZDART" version
assert_output_contains "azd help shows usage"         "COMMANDS"     "$AZDART" help

# --- Unknown command ---
echo ""
echo "-- Error handling --"
assert_fail "azd unknown-cmd fails" "$AZDART" nonexistent

# --- Case subcommand help ---
echo ""
echo "-- Case management --"
assert_output_contains "azd case shows subcommands"   "create"       "$AZDART" case
assert_output_contains "azd case shows subcommands"   "close"        "$AZDART" case

# --- VM subcommand help ---
echo ""
echo "-- VM management --"
assert_output_contains "azd vm shows subcommands"     "start"        "$AZDART" vm
assert_output_contains "azd vm shows subcommands"     "freeze"       "$AZDART" vm

# --- AI subcommand help ---
echo ""
echo "-- AI assistant --"
assert_output_contains "azd ai shows subcommands"     "analyze"      "$AZDART" ai
assert_output_contains "azd ai shows subcommands"     "download"     "$AZDART" ai

# --- Setup subcommand help ---
echo ""
echo "-- Setup --"
assert_output_contains "azd setup shows subcommands"  "gpu"          "$AZDART" setup
assert_output_contains "azd setup shows subcommands"  "gpg"          "$AZDART" setup

# --- Verify without args ---
echo ""
echo "-- Verify --"
assert_output_contains "azd verify shows usage"       "evidence"     "$AZDART" verify

# --- Summary ---
echo ""
echo "================================"
echo "  Results: $PASS passed, $FAIL failed"
echo "================================"
echo ""

if [ "$FAIL" -gt 0 ]; then
  exit 1
fi
