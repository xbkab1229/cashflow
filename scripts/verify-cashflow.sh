#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

MODE="full"
PREVIEW_DIR=""
KEEP_PREVIEWS=0
UPDATE_PREVIEWS=0

usage() {
  cat <<'EOF'
Usage: ./scripts/verify-cashflow.sh [--doctor|--quick|--ui-smoke|--full] [--keep-previews <dir>] [--update-previews <dir>]

Modes:
  --doctor                 Check toolchain, branch, skill symlinks, brain/backlog, and app signature
  --quick                  Run --doctor, swift-format lint --strict, and swift test
  --ui-smoke               Build app if missing and run interactive offscreen UI smoke checks
  --full (default)         Run --quick, build-app.sh, codesign verify, offscreen previews, and --ui-smoke

Preview options (for --full):
  --keep-previews <dir>    Render preview PNGs into <dir> and leave them on disk
  --update-previews <dir>  Render preview PNGs into <dir> (e.g. docs/assets) to refresh tracked assets

Safety: Never touches UserDefaults (dev.cashflow.app) or macOS Keychain.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --doctor)
      MODE="doctor"
      shift
      ;;
    --quick)
      MODE="quick"
      shift
      ;;
    --ui-smoke)
      MODE="ui-smoke"
      shift
      ;;
    --full)
      MODE="full"
      shift
      ;;
    --keep-previews)
      [[ $# -ge 2 ]] || { echo "Missing directory for --keep-previews" >&2; exit 2; }
      PREVIEW_DIR="$2"
      KEEP_PREVIEWS=1
      shift 2
      ;;
    --update-previews)
      [[ $# -ge 2 ]] || { echo "Missing directory for --update-previews" >&2; exit 2; }
      PREVIEW_DIR="$2"
      UPDATE_PREVIEWS=1
      KEEP_PREVIEWS=1
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

DOCTOR_STATUS="skip"
LINT_STATUS="skip"
TEST_STATUS="skip"
BUILD_STATUS="skip"
PREVIEW_STATUS="skip"
UI_SMOKE_STATUS="skip"
TEST_SUMMARY=""
PREVIEW_SUMMARY=""
TEMP_PREVIEW_DIR=""

cleanup() {
  if [[ -n "$TEMP_PREVIEW_DIR" && -d "$TEMP_PREVIEW_DIR" ]]; then
    rm -rf "$TEMP_PREVIEW_DIR"
  fi
}
trap cleanup EXIT

run_doctor() {
  echo "==> Doctor checks"
  local failed=0

  local macos_ver
  macos_ver="$(sw_vers -productVersion)"
  echo "  macOS: $macos_ver"

  if xcodebuild -version >/dev/null 2>&1; then
    echo "  Xcode: $(xcodebuild -version | head -n 1)"
  else
    echo "  ERROR: xcodebuild not available" >&2
    failed=1
  fi

  if swift --version >/dev/null 2>&1; then
    echo "  Swift: $(swift --version | head -n 1)"
  else
    echo "  ERROR: swift not available" >&2
    failed=1
  fi

  if xcrun swift-format --version >/dev/null 2>&1; then
    echo "  swift-format: $(xcrun swift-format --version)"
  else
    echo "  ERROR: xcrun swift-format not available" >&2
    failed=1
  fi

  local branch
  branch="$(git rev-parse --abbrev-ref HEAD)"
  echo "  Branch: $branch"
  if [[ "$branch" == "main" ]]; then
    echo "  WARNING: Currently on protected 'main' branch. Create a feature branch before editing/committing."
  fi

  for agent_dir in .gemini .claude .codex; do
    local link_path="$ROOT_DIR/$agent_dir/skills"
    if [[ -L "$link_path" ]]; then
      local target
      target="$(readlink "$link_path")"
      if [[ "$target" == "../.agents/skills" && -d "$link_path" ]]; then
        echo "  Symlink: $agent_dir/skills -> $target (ok)"
      else
        echo "  ERROR: $agent_dir/skills points to '$target' (expected '../.agents/skills')" >&2
        failed=1
      fi
    else
      echo "  ERROR: $agent_dir/skills is missing or not a symlink" >&2
      failed=1
    fi
  done

  for req_file in ".agents/brain/index.md" ".agents/backlog/todos.md"; do
    if [[ -f "$ROOT_DIR/$req_file" ]]; then
      echo "  File: $req_file (ok)"
    else
      echo "  ERROR: Missing $req_file" >&2
      failed=1
    fi
  done

  if [[ -d "$ROOT_DIR/build/Cashflow.app" ]]; then
    if codesign --verify --deep --strict "$ROOT_DIR/build/Cashflow.app" >/dev/null 2>&1; then
      echo "  App signature: build/Cashflow.app (ok, ad-hoc verified)"
    else
      echo "  WARNING: build/Cashflow.app exists but failed codesign verification"
    fi
  else
    echo "  App bundle: build/Cashflow.app not built yet"
  fi

  if [[ "$failed" -ne 0 ]]; then
    DOCTOR_STATUS="fail"
    exit 1
  fi
  DOCTOR_STATUS="pass"
}

run_lint() {
  echo "==> Format lint (strict)"
  if xcrun swift-format lint --strict --configuration .swift-format --recursive Sources Tests Package.swift; then
    LINT_STATUS="pass"
  else
    LINT_STATUS="fail"
    echo "Tip: run 'xcrun swift-format format --in-place --configuration .swift-format --recursive Sources Tests Package.swift'" >&2
    exit 1
  fi
}

run_tests() {
  echo "==> Unit tests"
  local test_log
  test_log="$(mktemp)"
  if swift test 2>&1 | tee "$test_log"; then
    TEST_STATUS="pass"
    TEST_SUMMARY="$(awk '/Test Suite '\''[^'\'']+\.xctest'\'' passed/{next_exec=1; next} next_exec && /Executed [0-9]+ tests?/{if (match($0, /Executed [0-9]+/)) total += substr($0, RSTART+9, RLENGTH-9); if (match($0, /with [0-9]+ failures/)) fails += substr($0, RSTART+5, RLENGTH-14); next_exec=0} END{if (total > 0) printf "%d tests, %d failures", total, fails}' "$test_log" || true)"
    rm -f "$test_log"
  else
    TEST_STATUS="fail"
    rm -f "$test_log"
    exit 1
  fi
}

run_build_and_previews() {
  echo "==> Build & ad-hoc sign"
  ./scripts/build-app.sh
  codesign --verify --deep --strict "$ROOT_DIR/build/Cashflow.app"
  BUILD_STATUS="pass"

  echo "==> Render offscreen 2x Retina previews"
  local target_dir
  if [[ "$KEEP_PREVIEWS" -eq 1 ]]; then
    target_dir="$PREVIEW_DIR"
    mkdir -p "$target_dir"
  else
    TEMP_PREVIEW_DIR="$(mktemp -d -t cashflow-previews)"
    target_dir="$TEMP_PREVIEW_DIR"
  fi

  "$ROOT_DIR/build/Cashflow.app/Contents/MacOS/Cashflow" --render-previews "$target_dir"

  local png_count=0
  local bad_count=0
  local png
  while IFS= read -r -d '' png; do
    png_count=$((png_count + 1))
    local pw ph
    pw="$(sips -g pixelWidth "$png" 2>/dev/null | awk '/pixelWidth/ {print $2}' || echo 0)"
    ph="$(sips -g pixelHeight "$png" 2>/dev/null | awk '/pixelHeight/ {print $2}' || echo 0)"
    if [[ -z "$pw" || -z "$ph" || "$pw" -le 0 || "$ph" -le 0 ]]; then
      echo "  ERROR: Invalid PNG dimensions for $png" >&2
      bad_count=$((bad_count + 1))
    else
      echo "  OK: $(basename "$png") (${pw}x${ph})"
    fi
  done < <(find "$target_dir" -maxdepth 1 -name '*.png' -print0 | sort -z)

  if [[ "$png_count" -eq 0 || "$bad_count" -ne 0 ]]; then
    PREVIEW_STATUS="fail"
    echo "ERROR: Preview verification failed (count=$png_count, invalid=$bad_count)" >&2
    exit 1
  fi

  PREVIEW_STATUS="pass"
  if [[ "$UPDATE_PREVIEWS" -eq 1 ]]; then
    PREVIEW_SUMMARY="${png_count} PNGs updated in ${target_dir}"
  elif [[ "$KEEP_PREVIEWS" -eq 1 ]]; then
    PREVIEW_SUMMARY="${png_count} PNGs saved in ${target_dir}"
  else
    PREVIEW_SUMMARY="${png_count} PNGs verified (temp dir cleaned)"
  fi
}

run_ui_smoke() {
  echo "==> Interactive UI smoke checks"
  if [[ ! -x "$ROOT_DIR/build/Cashflow.app/Contents/MacOS/Cashflow" ]]; then
    echo "  build/Cashflow.app not found; building first..."
    ./scripts/build-app.sh
    BUILD_STATUS="pass"
  fi
  if "$ROOT_DIR/build/Cashflow.app/Contents/MacOS/Cashflow" --ui-smoke; then
    UI_SMOKE_STATUS="pass"
  else
    UI_SMOKE_STATUS="fail"
    exit 1
  fi
}

print_evidence() {
  local sha branch
  sha="$(git rev-parse --short HEAD)"
  branch="$(git rev-parse --abbrev-ref HEAD)"
  cat <<EOF

--- Verification Evidence ---
Branch:   $branch ($sha)
Mode:     $MODE
Doctor:   $DOCTOR_STATUS
Lint:     $LINT_STATUS
Tests:    $TEST_STATUS${TEST_SUMMARY:+ ($TEST_SUMMARY)}
Build:    $BUILD_STATUS
Previews: $PREVIEW_STATUS${PREVIEW_SUMMARY:+ ($PREVIEW_SUMMARY)}
UISmoke:  $UI_SMOKE_STATUS
LiveData: untouched (UserDefaults/Keychain not modified)
-----------------------------
EOF
}

run_doctor
if [[ "$MODE" == "quick" || "$MODE" == "full" ]]; then
  run_lint
  run_tests
fi
if [[ "$MODE" == "full" ]]; then
  run_build_and_previews
  run_ui_smoke
elif [[ "$MODE" == "ui-smoke" ]]; then
  run_ui_smoke
fi
print_evidence
