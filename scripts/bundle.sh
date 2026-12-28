#!/usr/bin/env bash
#
# Génère les archives de distribution, par OS, depuis la racine du dépôt.
#
# Usage (depuis la racine du dépôt) :
#   ./scripts/bundle.sh                  # bundles pour linux, macos et windows
#   ./scripts/bundle.sh --os linux       # uniquement Linux
#   ./scripts/bundle.sh --os linux,macos # Linux et macOS
#   ./scripts/bundle.sh --version 1.1.0  # force la version (défaut : fichier version)
#   ./scripts/bundle.sh --out-dir dist   # dossier de sortie (défaut : bundle/)
#   ./scripts/bundle.sh --dry-run        # affiche le plan sans rien créer
#   ./scripts/bundle.sh --help
#
# Produit, pour chaque OS, dans <out-dir>/ :
#   lucky_terminal-<os>-v<version>.tar.gz   (linux et macos uniquement)
#   lucky_terminal-<os>-v<version>.zip      (tous les OS, seul format pour windows)
#   SHA256SUMS        sommes de contrôle des archives générées
#
# Contenu de chaque archive (extraction dans un dossier unique) :
#   <os>/            scripts, configs et polices de la plateforme
#   scripts/         helpers partagés (requis par linux/ et macos/)
#   themes/          thèmes Oh My Posh (source unique du .omp.json)
#   README.md        documentation racine
#   LICENSE          licence MIT
#   header.svg       bannière du README
#   VERSION          version embarquée (pour le marqueur d'installation)
#
# Exclut : TODO.md, suggestion.md, tree.txt, .git/, les deux autres dossiers OS,
# tests/, .github/, .cursor/ et les dotfiles de dev.
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
# shellcheck source=./_common.sh
. "${SCRIPT_DIR}/_common.sh"

cd "$REPO_ROOT" || exit "$LUCKY_EXIT_GENERIC"

OS_LIST="all"
VERSION=""
OUT_DIR="bundle"
OS_TARGETS=()
BUNDLE_FILES=()
GENERATED_ARCHIVES=()

parse_common_args "$@"

i=0
while [[ $i -lt ${#LUCKY_REMAINING_ARGS[@]} ]]; do
  arg="${LUCKY_REMAINING_ARGS[$i]}"
  case "$arg" in
    --os)
      i=$((i + 1))
      OS_LIST="${LUCKY_REMAINING_ARGS[$i]:-}"
      ;;
    --version)
      i=$((i + 1))
      VERSION="${LUCKY_REMAINING_ARGS[$i]:-}"
      ;;
    --out-dir)
      i=$((i + 1))
      OUT_DIR="${LUCKY_REMAINING_ARGS[$i]:-}"
      ;;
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

[[ -n "$OS_LIST" ]] || die "Option --os vide." "$LUCKY_EXIT_USAGE"
[[ -n "$OUT_DIR" ]] || die "Option --out-dir vide." "$LUCKY_EXIT_USAGE"

# --- Version -------------------------------------------------------------
if [[ -z "$VERSION" ]]; then
  if [[ -f "version" ]]; then
    VERSION="$(tr -d '[:space:]' <"version")"
  elif command -v git >/dev/null 2>&1 && git rev-parse >/dev/null 2>&1; then
    VERSION="$(git describe --tags --abbrev=0 2>/dev/null || true)"
    VERSION="${VERSION#v}"
  fi
fi
[[ -n "$VERSION" ]] || die "Version introuvable : utilise --version, crée un fichier version, ou pose un tag git." "$LUCKY_EXIT_USAGE"

# --- Résolution de la liste des OS --------------------------------------
resolve_os_targets() {
  OS_TARGETS=()
  if [[ "$OS_LIST" == "all" ]]; then
    OS_TARGETS=(linux macos windows)
    return
  fi
  local os
  IFS=',' read -r -a OS_TARGETS <<<"$OS_LIST"
  for os in "${OS_TARGETS[@]}"; do
    case "$os" in
      linux | macos | windows) ;;
      *) die "OS inconnu : $os (attendu linux, macos ou windows)." "$LUCKY_EXIT_USAGE" ;;
    esac
  done
  [[ ${#OS_TARGETS[@]} -gt 0 ]] || die "Aucun OS valide fourni via --os." "$LUCKY_EXIT_USAGE"
}

# --- Collecte des fichiers (chemins relatifs à la racine) ----------------
bundle_collect_files() {
  local os="$1"
  BUNDLE_FILES=()
  local f
  if command -v git >/dev/null 2>&1 && git rev-parse >/dev/null 2>&1; then
    while IFS= read -r f; do
      [[ -n "$f" ]] && BUNDLE_FILES+=("$f")
    done < <(git ls-files -- "$os/" "scripts/" "themes/" "README.md" "LICENSE" "header.svg")
  else
    while IFS= read -r f; do
      [[ -n "$f" ]] && BUNDLE_FILES+=("$f")
    done < <(find "$os" scripts themes -type f 2>/dev/null)
    for f in README.md LICENSE header.svg; do
      [[ -f "$f" ]] && BUNDLE_FILES+=("$f")
    done
  fi
}

# --- Formats d'archive par OS --------------------------------------------
# Linux/macOS : tar.gz + zip. Windows : zip uniquement (le tar.gz n'y sert pas).
bundle_formats_for_os() {
  local os="$1"
  case "$os" in
    windows) echo "zip" ;;
    *) echo "tar.gz zip" ;;
  esac
}

# --- Génération d'un bundle pour un OS -----------------------------------
bundle_one() {
  local os="$1"
  local prefix="lucky_terminal-${os}-v${VERSION}"
  local staging="$OUT_DIR/.staging/${prefix}"
  local f dest dir format

  log_info "=== Bundle $os (v$VERSION) ==="
  bundle_collect_files "$os"
  if [[ ${#BUNDLE_FILES[@]} -eq 0 ]]; then
    die "Aucun fichier à embarquer pour $os (dossier $os introuvable ?)." "$LUCKY_EXIT_MISSING_FILE"
  fi
  log_info "    ${#BUNDLE_FILES[@]} fichier(s) à embarquer."

  lucky_run rm -rf "$staging"

  for f in "${BUNDLE_FILES[@]}"; do
    dest="$staging/$f"
    dir="$(dirname "$dest")"
    lucky_run mkdir -p "$dir"
    lucky_run cp "$f" "$dest"
  done

  # Fichier VERSION embarqué (lu par install.sh pour écrire le marqueur d'install).
  if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
    log_info "    [dry-run] VERSION -> $staging/VERSION"
  else
    printf '%s\n' "$VERSION" >"$staging/VERSION"
  fi

  for format in $(bundle_formats_for_os "$os"); do
    if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
      case "$format" in
        tar.gz) log_info "    [dry-run] tar -czf $OUT_DIR/${prefix}.tar.gz" ;;
        zip) log_info "    [dry-run] zip -rq $OUT_DIR/${prefix}.zip" ;;
      esac
    else
      case "$format" in
        tar.gz) (cd "$OUT_DIR/.staging" && tar -czf "../${prefix}.tar.gz" "$prefix") ;;
        zip) (cd "$OUT_DIR/.staging" && zip -rq "../${prefix}.zip" "$prefix") ;;
      esac
      log_ok "    $OUT_DIR/${prefix}.${format}"
    fi
    GENERATED_ARCHIVES+=("${prefix}.${format}")
  done

  lucky_run rm -rf "$staging"
}

# --- Sommes de contrôle --------------------------------------------------
write_checksums() {
  local sums="$OUT_DIR/SHA256SUMS"
  if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
    log_info "    [dry-run] $sums (${#GENERATED_ARCHIVES[@]} entrée(s))"
    return
  fi
  [[ ${#GENERATED_ARCHIVES[@]} -gt 0 ]] || die "Aucune archive générée — impossible d'écrire SHA256SUMS." "$LUCKY_EXIT_GENERIC"
  local a hash
  : >"$sums"
  for a in "${GENERATED_ARCHIVES[@]}"; do
    hash="$(lucky_sha256 "$OUT_DIR/$a")"
    printf '%s  %s\n' "$hash" "$a" >>"$sums"
  done
  log_ok "    $sums"
}

# --- Exécution -----------------------------------------------------------
log_info "=== Bundle Lucky Terminal — v$VERSION ==="

resolve_os_targets
lucky_run mkdir -p "$OUT_DIR"

if [[ "${LUCKY_DRY_RUN:-0}" -eq 0 ]]; then
  require_cmd zip
  # tar n'est nécessaire que si au moins un OS non-Windows est ciblé.
  _needs_tar=0
  for os in "${OS_TARGETS[@]}"; do
    [[ "$os" != "windows" ]] && _needs_tar=1
  done
  [[ "$_needs_tar" -eq 1 ]] && require_cmd tar
fi

for os in "${OS_TARGETS[@]}"; do
  bundle_one "$os"
done

lucky_run rm -rf "$OUT_DIR/.staging"

write_checksums

echo ""
if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
  log_info "(mode --dry-run : aucune archive réellement créée.)"
else
  log_ok "Bundles générés dans $OUT_DIR/ :"
  for os in "${OS_TARGETS[@]}"; do
    for format in $(bundle_formats_for_os "$os"); do
      log_info "    lucky_terminal-${os}-v${VERSION}.${format}"
    done
  done
fi
