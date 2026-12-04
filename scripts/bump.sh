#!/usr/bin/env bash
# Syncs valance_ui, valence_pkpd, and valence_drug_data_list refs in
# ValanceFlutter/pubspec.yaml, regenerates a CI-clean pubspec.lock (with
# pubspec_overrides.yaml temporarily disabled), and runs analyze + tests.
#
# Usage:
#   ./scripts/bump.sh                 # Pin latest git tag (fallback HEAD SHA) of each sibling repo
#   ./scripts/bump.sh --sha           # Pin exact HEAD commit SHAs (nightly mode)
#   ./scripts/bump.sh --commit        # Also commit pubspec.yaml + pubspec.lock
#   ./scripts/bump.sh --skip-tests    # Only run flutter pub get + flutter analyze

set -euo pipefail

MODE="tag"
DO_COMMIT=false
SKIP_TESTS=false

for arg in "$@"; do
  case "$arg" in
    --sha) MODE="sha" ;;
    --tag) MODE="tag" ;;
    --commit) DO_COMMIT=true ;;
    --skip-tests) SKIP_TESTS=true ;;
    -h|--help)
      sed -n '2,12p' "$0"
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

resolve_ref() {
  local repo_dir="$1"
  if [[ "$MODE" == "tag" ]]; then
    local tag
    tag="$(git -C "$repo_dir" describe --tags --abbrev=0 2>/dev/null || true)"
    if [[ -n "$tag" ]]; then
      echo "$tag"
      return
    fi
  fi
  git -C "$repo_dir" rev-parse HEAD
}

UI_REF="$(resolve_ref "../ValanceUIFlutter")"
PKPD_REF="$(resolve_ref "../ValencePKPD")"
DATA_REF="$(resolve_ref "../ValenceDrugDataList")"

echo "Pinning dependency refs ($MODE mode):"
echo "  valance_ui             -> $UI_REF"
echo "  valence_pkpd           -> $PKPD_REF"
echo "  valence_drug_data_list -> $DATA_REF"

python3 - "$UI_REF" "$PKPD_REF" "$DATA_REF" <<'PY'
import re, sys, pathlib

ui_ref, pkpd_ref, data_ref = sys.argv[1:4]
p = pathlib.Path("pubspec.yaml")
text = p.read_text(encoding="utf-8")

def replace_ref(src: str, pkg: str, ref: str) -> str:
    pattern = rf"(  {pkg}:\n    git:\n      url: [^\n]+\n      ref: )[^\n]+"
    out, count = re.subn(pattern, rf"\g<1>{ref}", src, count=1)
    if count != 1:
        raise RuntimeError(f"Failed to locate git ref block for {pkg}")
    return out

text = replace_ref(text, "valance_ui", ui_ref)
text = replace_ref(text, "valence_pkpd", pkpd_ref)
text = replace_ref(text, "valence_drug_data_list", data_ref)
p.write_text(text, encoding="utf-8")
PY

HAD_OVERRIDES=false
if [[ -f pubspec_overrides.yaml ]]; then
  HAD_OVERRIDES=true
  mv pubspec_overrides.yaml pubspec_overrides.yaml.bump.bak
fi

cleanup() {
  if [[ "$HAD_OVERRIDES" == true && -f pubspec_overrides.yaml.bump.bak ]]; then
    mv pubspec_overrides.yaml.bump.bak pubspec_overrides.yaml
  fi
}
trap cleanup EXIT

flutter pub get
flutter analyze
if [[ "$SKIP_TESTS" == false ]]; then
  flutter test
fi

if [[ "$DO_COMMIT" == true ]]; then
  git add pubspec.yaml pubspec.lock
  git commit -m "chore(deps): bump ui ($UI_REF), pkpd ($PKPD_REF), data ($DATA_REF)"
fi

echo "Done! pubspec.yaml and pubspec.lock are verified and CI-ready."
