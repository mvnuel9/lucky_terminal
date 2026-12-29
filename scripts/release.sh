#!/usr/bin/env bash
#
# scripts/release.sh — Construit les bundles, génère les checksums puis crée
# la release GitHub correspondante via `gh`.
#
# Usage (depuis la racine du dépôt) :
#   ./scripts/release.sh                     # version auto (CI : GITHUB_REF_NAME)
#   ./scripts/release.sh --version 1.1.0     # force la version
#   ./scripts/release.sh --notes-file RELEASE_NOTES/v1.1.0.md
#   ./scripts/release.sh --draft             # release en brouillon
#   ./scripts/release.sh --prerelease        # release en pré-version
#   ./scripts/release.sh --dry-run           # affiche le plan sans rien créer
#   ./scripts/release.sh --help
#
# Déroulé :
#   1. Détermine la version (--version > GITHUB_REF_NAME > tag git > fichier version).
#   2. Lance scripts/bundle.sh --version <V>  (bundles .tar.gz/.zip + SHA256SUMS).
#   3. Crée la release GitHub via `gh release create v<V> <assets>`.
#
# Les notes sont résolues dans l'ordre : --notes-file > RELEASE_NOTES/v<V>.md
# > notes génériques générées automatiquement.
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
# shellcheck source=./_common.sh
. "${SCRIPT_DIR}/_common.sh"

cd "$REPO_ROOT" || exit "$LUCKY_EXIT_GENERIC"

VERSION=""
NOTES_FILE=""
DRAFT=0
PRERELEASE=0
ASSETS=()
NOTES_FILE_RESOLVED=""
NOTES_TMP=""

parse_common_args "$@"

i=0
while [[ $i -lt ${#LUCKY_REMAINING_ARGS[@]} ]]; do
  arg="${LUCKY_REMAINING_ARGS[$i]}"
  case "$arg" in
    --version)
      i=$((i + 1))
      VERSION="${LUCKY_REMAINING_ARGS[$i]:-}"
      ;;
    --notes-file)
      i=$((i + 1))
      NOTES_FILE="${LUCKY_REMAINING_ARGS[$i]:-}"
      ;;
    --draft) DRAFT=1 ;;
    --prerelease) PRERELEASE=1 ;;
    --help | -h)
      awk '/^#/{print; next} {exit}' "$0"
      exit 0
      ;;
    *)
      log_warn "Option inconnue ignorée : $arg"
      ;;
  esac
  i=$((i + 1))
done

# --- Version -------------------------------------------------------------
if [[ -n "$VERSION" ]]; then
  :
elif [[ -n "${GITHUB_REF_NAME:-}" ]]; then
  VERSION="${GITHUB_REF_NAME#v}"
elif git_tag="$(git describe --exact-match --tags 2>/dev/null || true)" && [[ -n "$git_tag" ]]; then
  VERSION="${git_tag#v}"
elif [[ -f "version" ]]; then
  VERSION="$(tr -d '[:space:]' <"version")"
fi
[[ -n "$VERSION" ]] || die "Version introuvable : utilise --version, pousse un tag v*, ou crée un fichier version." "$LUCKY_EXIT_USAGE"
TAG="v${VERSION#v}"

if [[ "${LUCKY_DRY_RUN:-0}" -eq 0 ]]; then
  require_cmd git
  require_cmd gh "https://cli.github.com/"
fi

# --- Construction des bundles --------------------------------------------
log_info "=== Release Lucky Terminal — v$VERSION ==="

BUNDLE_ARGS=(--version "$VERSION")
if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
  BUNDLE_ARGS+=(--dry-run)
fi
log_info "Génération des bundles + SHA256SUMS (scripts/bundle.sh)..."
bash "${SCRIPT_DIR}/bundle.sh" "${BUNDLE_ARGS[@]}"
log_info "Construction du paquet .deb (packaging/linux/build-deb.sh)..."
bash "${SCRIPT_DIR}/../packaging/linux/build-deb.sh" "${BUNDLE_ARGS[@]}"

# wixl n'accepte que des versions X.Y.Z (pas de préversion).
if command -v wixl >/dev/null 2>&1 && command -v msibuild >/dev/null 2>&1 && [[ "${VERSION#v}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  log_info "Construction de l'installateur .msi (packaging/windows/build-msi.sh)..."
  bash "${SCRIPT_DIR}/../packaging/windows/build-msi.sh" "${BUNDLE_ARGS[@]}"
else
  log_warn "wixl absent ou version non X.Y.Z : pas de .msi."
fi

# --- Collecte des assets --------------------------------------------------
collect_assets() {
  ASSETS=()
  if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
    return 0
  fi
  local a
  shopt -s nullglob
  for a in bundle/lucky_terminal-*-v"${VERSION}".tar.gz bundle/lucky_terminal-*-v"${VERSION}".zip; do
    ASSETS+=("$a")
  done
  shopt -u nullglob
  local deb="bundle/lucky-terminal_${VERSION#v}_all.deb"
  if [[ -f "$deb" ]]; then
    ASSETS+=("$deb")
    printf '%s  %s\n' "$(lucky_sha256 "$deb")" "${deb#bundle/}" >>"bundle/SHA256SUMS"
  fi
  local msi="bundle/lucky-terminal_${VERSION#v}.msi"
  if [[ -f "$msi" ]]; then
    ASSETS+=("$msi")
    printf '%s  %s\n' "$(lucky_sha256 "$msi")" "${msi#bundle/}" >>"bundle/SHA256SUMS"
  fi
  [[ -f "bundle/SHA256SUMS" ]] && ASSETS+=("bundle/SHA256SUMS")
  [[ ${#ASSETS[@]} -gt 0 ]] || die "Aucun asset trouvé dans bundle/ — lancez scripts/bundle.sh d'abord." "$LUCKY_EXIT_MISSING_FILE"
}

# --- Notes de release -----------------------------------------------------
resolve_notes() {
  if [[ -n "$NOTES_FILE" ]]; then
    [[ -f "$NOTES_FILE" ]] || die "Fichier de notes introuvable : $NOTES_FILE" "$LUCKY_EXIT_MISSING_FILE"
    NOTES_FILE_RESOLVED="$NOTES_FILE"
    return
  fi
  if [[ -f "RELEASE_NOTES/v${VERSION}.md" ]]; then
    NOTES_FILE_RESOLVED="RELEASE_NOTES/v${VERSION}.md"
    return
  fi
  NOTES_TMP="$(mktemp -t lucky-release-notes-XXXXXX)"
  NOTES_FILE_RESOLVED="$NOTES_TMP"
  {
    echo "Version v${VERSION} de Lucky Terminal."
    echo
    echo "## Assets"
    if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
      echo "- lucky_terminal-<os>-v${VERSION}.tar.gz"
      echo "- lucky_terminal-<os>-v${VERSION}.zip"
      echo "- SHA256SUMS"
    else
      local a
      for a in "${ASSETS[@]}"; do
        echo "- $a"
      done
    fi
    echo
    echo "Instructions d'installation : voir README.md."
  } >"$NOTES_TMP"
}

cleanup_notes() {
  if [[ -n "$NOTES_TMP" && -f "$NOTES_TMP" ]]; then
    rm -f "$NOTES_TMP"
  fi
}
trap cleanup_notes EXIT

# --- Création de la release ----------------------------------------------
create_release() {
  local gh_args=()
  gh_args=(release create "$TAG")
  if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
    gh_args+=("bundle/lucky_terminal-<os>-v${VERSION}.tar.gz" "bundle/lucky_terminal-<os>-v${VERSION}.zip" "bundle/SHA256SUMS")
  else
    local a
    for a in "${ASSETS[@]}"; do
      gh_args+=("$a")
    done
  fi
  gh_args+=(--title "$TAG")
  gh_args+=(--notes-file "$NOTES_FILE_RESOLVED")
  [[ "$DRAFT" -eq 1 ]] && gh_args+=(--draft)
  [[ "$PRERELEASE" -eq 1 ]] && gh_args+=(--prerelease)

  if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
    log_info "[dry-run] gh ${gh_args[*]}"
    return 0
  fi
  gh "${gh_args[@]}"
}

# --- Exécution -----------------------------------------------------------
collect_assets
resolve_notes
create_release

if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
  echo ""
  log_info "(mode --dry-run : aucune release réellement créée.)"
else
  echo ""
  log_ok "Release créée : $TAG"
  gh release view "$TAG" || log_warn "Impossible de confirmer la release (gh release view)."
fi
