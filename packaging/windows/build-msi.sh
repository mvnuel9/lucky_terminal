#!/usr/bin/env bash
#
# packaging/windows/build-msi.sh — Construit l'installateur Windows (.msi).
#
# Se lance sous Linux avec wixl (sudo apt install wixl msitools). Le .msi s'installe pour
# l'utilisateur courant, sans droits administrateur, et ajoute la commande
# `lucky-terminal` au PATH. La configuration se fait ensuite avec
# `lucky-terminal install`.
#
# Usage (depuis la racine du dépôt) :
#   ./packaging/windows/build-msi.sh                    # version du dernier tag
#   ./packaging/windows/build-msi.sh --version 2.1.0    # X.Y.Z obligatoire
#   ./packaging/windows/build-msi.sh --out-dir bundle   # défaut : bundle/
#   ./packaging/windows/build-msi.sh --dry-run
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
# shellcheck source=../../scripts/_common.sh
. "${REPO_ROOT}/scripts/_common.sh"

VERSION=""
OUT_DIR="${REPO_ROOT}/bundle"
parse_common_args "$@"
set -- ${LUCKY_REMAINING_ARGS[@]+"${LUCKY_REMAINING_ARGS[@]}"}
while [[ $# -gt 0 ]]; do
  case "$1" in
    --version)
      VERSION="${2:-}"
      shift 2
      ;;
    --out-dir)
      OUT_DIR="${2:-}"
      shift 2
      ;;
    --help | -h)
      awk '/^#/{print; next} {exit}' "$0"
      exit 0
      ;;
    *) die "Option inconnue : $1" "$LUCKY_EXIT_USAGE" ;;
  esac
done

if [[ -z "$VERSION" ]]; then
  VERSION="$(git -C "$REPO_ROOT" describe --tags --abbrev=0 2>/dev/null || true)"
fi
VERSION="${VERSION#v}"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "Un .msi exige une version X.Y.Z (reçu : « $VERSION »)." "$LUCKY_EXIT_USAGE"

msi="${OUT_DIR}/lucky-terminal_${VERSION}.msi"
if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
  log_info "[dry-run] construction de $msi"
  exit "$LUCKY_EXIT_OK"
fi
require_cmd wixl "sudo apt install wixl msitools"
require_cmd msibuild "sudo apt install msitools"
require_cmd git
require_cmd python3

staging="$(mktemp -d -t lucky-msi-XXXXXX)"
# shellcheck disable=SC2064
trap "rm -rf '$staging'" EXIT
app="$staging/app"
mkdir -p "$app/bin"

# Seulement les fichiers suivis par git.
(cd "$REPO_ROOT" && git ls-files -z -- lucky-terminal.ps1 windows themes LICENSE \
  | while IFS= read -r -d '' file; do
    mkdir -p "$app/$(dirname "$file")"
    cp "$file" "$app/$file"
  done)
cp "$SCRIPT_DIR/lucky-terminal.cmd" "$app/bin/"
printf '%s\n' "$VERSION" >"$app/VERSION"
printf 'msi\n' >"$app/packaged"

python3 "$SCRIPT_DIR/wxs.py" "$app" "$VERSION" >"$staging/lucky-terminal.wxs"
mkdir -p "$OUT_DIR"
wixl --arch x64 -o "$msi" "$staging/lucky-terminal.wxs"
# wixl ignore Permanent="no" : sans le « - », la désinstallation laisserait
# l'entrée ajoutée au PATH.
msibuild "$msi" -q "UPDATE \`Environment\` SET \`Name\` = '=-PATH'"
log_ok "Installateur construit : $msi"
