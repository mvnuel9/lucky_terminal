#!/usr/bin/env bash
#
# packaging/linux/build-deb.sh — Construit le paquet Debian/Ubuntu.
#
# Le paquet installe seulement la commande `lucky-terminal` ; l'utilisateur
# configure ensuite son terminal avec `lucky-terminal install` (sans sudo).
#
# Usage (depuis la racine du dépôt) :
#   ./packaging/linux/build-deb.sh                      # version tirée de git
#   ./packaging/linux/build-deb.sh --version 2.1.0
#   ./packaging/linux/build-deb.sh --out-dir bundle     # défaut : bundle/
#   ./packaging/linux/build-deb.sh --dry-run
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

# Sans --version : dernier tag, complété du nombre de commits depuis (2.0.1+3.gabc).
if [[ -z "$VERSION" ]]; then
  VERSION="$(git -C "$REPO_ROOT" describe --tags 2>/dev/null | sed -E 's/^v//; s/-([0-9]+)-(g[0-9a-f]+)$/+\1.\2/' || true)"
fi
VERSION="${VERSION#v}"
[[ "$VERSION" =~ ^[0-9][0-9A-Za-z.+~]*$ ]] || die "Version invalide ou introuvable : « $VERSION » (utilisez --version)." "$LUCKY_EXIT_USAGE"

deb="${OUT_DIR}/lucky-terminal_${VERSION}_all.deb"
if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
  log_info "[dry-run] construction de $deb"
  exit "$LUCKY_EXIT_OK"
fi
require_cmd dpkg-deb
require_cmd git

umask 022
staging="$(mktemp -d -t lucky-deb-XXXXXX)"
# shellcheck disable=SC2064
trap "rm -rf '$staging'" EXIT
app="$staging/usr/share/lucky-terminal"
mkdir -p "$app" "$staging/usr/bin" "$staging/usr/share/doc/lucky-terminal" "$staging/DEBIAN"

# Seulement les fichiers suivis par git : ni brouillons ni journaux locaux.
(cd "$REPO_ROOT" && git ls-files -z -- lucky-terminal linux scripts themes \
  | while IFS= read -r -d '' file; do
    case "$file" in
      scripts/bundle.sh | scripts/release.sh | scripts/lint.* | linux/linux.png) continue ;;
    esac
    mkdir -p "$app/$(dirname "$file")"
    cp "$file" "$app/$file"
  done)
printf '%s\n' "$VERSION" >"$app/VERSION"
printf 'deb\n' >"$app/packaged"
chmod -R u=rwX,go=rX "$staging"
chmod 755 "$app/lucky-terminal"
ln -s ../share/lucky-terminal/lucky-terminal "$staging/usr/bin/lucky-terminal"
cp "$REPO_ROOT/LICENSE" "$staging/usr/share/doc/lucky-terminal/copyright"

cat >"$staging/DEBIAN/control" <<CONTROL
Package: lucky-terminal
Version: $VERSION
Architecture: all
Maintainer: mvnuel9 <mvnuel9@users.noreply.github.com>
Depends: bash, curl, git
Recommends: zsh, python3
Section: utils
Priority: optional
Homepage: https://github.com/mvnuel9/lucky_terminal
Description: theme de terminal Mvnuel (zsh, Oh My Posh)
 Installe la commande lucky-terminal. Lancez ensuite
 « lucky-terminal install » sans sudo pour configurer votre compte.
CONTROL

cat >"$staging/DEBIAN/postinst" <<'POSTINST'
#!/bin/sh
set -e
if [ "$1" = configure ]; then
  if [ -z "$2" ]; then
    echo "Lucky Terminal : lancez « lucky-terminal install » (sans sudo)."
  else
    echo "Lucky Terminal : lancez « lucky-terminal update » pour appliquer la mise à jour."
  fi
fi
POSTINST
cat >"$staging/DEBIAN/prerm" <<'PRERM'
#!/bin/sh
set -e
if [ "$1" = remove ]; then
  echo "Lucky Terminal : la configuration de vos comptes reste en place."
  echo "Pour la retirer, lancez « lucky-terminal uninstall » avant de supprimer le paquet."
fi
PRERM
chmod 755 "$staging/DEBIAN/postinst" "$staging/DEBIAN/prerm"
chmod 755 "$staging"

mkdir -p "$OUT_DIR"
dpkg-deb --root-owner-group --build "$staging" "$deb" >/dev/null
log_ok "Paquet construit : $deb"
