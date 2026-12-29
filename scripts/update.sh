#!/usr/bin/env bash
#
# scripts/update.sh — Met à jour Lucky Terminal vers la dernière release.
#
# Usage :
#   ./scripts/update.sh              # met à jour vers la dernière release
#   ./scripts/update.sh --check      # affiche version installée vs distante (sans modifier)
#   ./scripts/update.sh --dry-run    # affiche le plan sans rien faire
#   ./lucky-terminal update [--check] [--dry-run]
#
# Deux chemins de mise à jour :
#   1. Dépôt git cloné   : `git pull` + ré-application de install_profile.sh.
#   2. Installé depuis une archive : téléchargement du dernier bundle de l'OS,
#      vérification SHA256, extraction, puis ré-application de install_profile.sh.
#
# Exit codes : 0 = à jour / mise à jour effectuée, 1 = (--check) mise à jour
#              disponible ou erreur générique.
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
# shellcheck source=./_common.sh
. "${SCRIPT_DIR}/_common.sh"

CHECK_ONLY=0
parse_common_args "$@"
set -- ${LUCKY_REMAINING_ARGS[@]+"${LUCKY_REMAINING_ARGS[@]}"}
for arg in "$@"; do
  case "$arg" in
    --check) CHECK_ONLY=1 ;;
    --help | -h)
      awk '/^#/{print; next} {exit}' "$0"
      exit 0
      ;;
    *) log_warn "Option inconnue ignorée : $arg" ;;
  esac
done

OS_NAME="$(lucky_os)"
case "$OS_NAME" in
  linux | macos) ;;
  *)
    log_error "Mise à jour non supportée sur '$OS_NAME'."
    log_info "Windows : pwsh -NoProfile -File lucky-terminal.ps1 update"
    exit "$LUCKY_EXIT_UNSUPPORTED_OS"
    ;;
esac

require_cmd curl

# --- Version installée ----------------------------------------------------
installed_version() {
  if [[ -f "$REPO_ROOT/packaged" ]]; then
    lucky_resolve_version "$REPO_ROOT"
  elif command -v git >/dev/null 2>&1 && git -C "$REPO_ROOT" rev-parse >/dev/null 2>&1; then
    local v
    v="$(git -C "$REPO_ROOT" describe --tags --abbrev=0 2>/dev/null || true)"
    echo "${v#v}"
  elif [[ -f "$HOME/.config/mvnuel/version" ]]; then
    tr -d '[:space:]' <"$HOME/.config/mvnuel/version"
  else
    echo "unknown"
  fi
}

# --- Dernière version distante (GitHub Releases) --------------------------
latest_version() {
  curl -fsSL --proto '=https' --tlsv1.2 --retry 3 --retry-delay 2 \
    "https://api.github.com/repos/mvnuel9/lucky_terminal/releases/latest" \
    | sed -nE 's/.*"tag_name"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/p' \
    | head -1 \
    | sed 's/^v//'
}

INSTALLED="$(installed_version)"
log_info "Version installée : $INSTALLED"

LATEST="$(latest_version || true)"
LATEST="${LATEST#v}"
if [[ -z "$LATEST" ]]; then
  die "Impossible de déterminer la dernière version (réseau ?)." "$LUCKY_EXIT_GENERIC"
fi
log_info "Dernière version   : $LATEST"

# --- Mode --check ---------------------------------------------------------
if [[ "$CHECK_ONLY" -eq 1 ]]; then
  if [[ "$INSTALLED" == "$LATEST" ]]; then
    log_ok "À jour ($INSTALLED)."
    exit "$LUCKY_EXIT_OK"
  fi
  log_info "Mise à jour disponible : $INSTALLED -> $LATEST."
  exit "$LUCKY_EXIT_GENERIC"
fi

# --- Installation par paquet ----------------------------------------------
# Le gestionnaire de paquets met à jour les fichiers ; on ne fait ici que
# réappliquer la configuration de l'utilisateur.
if [[ -f "$REPO_ROOT/packaged" ]]; then
  applied="$(tr -d '[:space:]' <"$HOME/.config/mvnuel/version" 2>/dev/null || true)"
  if [[ -n "$applied" && "$applied" != "$INSTALLED" ]]; then
    log_info "Paquet mis à jour ($applied -> $INSTALLED) : réapplication de la configuration..."
    PROFILE_ARGS=("--yes")
    [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]] && PROFILE_ARGS+=("--dry-run")
    bash "${REPO_ROOT}/${OS_NAME}/install_profile.sh" "${PROFILE_ARGS[@]}"
    lucky_write_version_marker "$INSTALLED"
  fi
  if [[ "$(printf '%s\n%s\n' "$INSTALLED" "$LATEST" | sort -V | tail -1)" == "$INSTALLED" ]]; then
    log_ok "Le paquet est à jour ($INSTALLED)."
  else
    log_info "Nouvelle version du paquet : $LATEST"
    log_info "Téléchargez le .deb, installez-le avec « sudo apt install ./<fichier>.deb »,"
    log_info "puis relancez « lucky-terminal update » :"
    log_info "  https://github.com/mvnuel9/lucky_terminal/releases/latest"
  fi
  exit "$LUCKY_EXIT_OK"
fi

if [[ "$INSTALLED" == "$LATEST" ]]; then
  log_ok "Déjà à jour ($INSTALLED)."
  exit "$LUCKY_EXIT_OK"
fi

log_info "Mise à jour : $INSTALLED -> $LATEST"

# --- Chemin 1 : dépôt git cloné -------------------------------------------
if command -v git >/dev/null 2>&1 && git -C "$REPO_ROOT" rev-parse >/dev/null 2>&1; then
  log_info "Dépôt git détecté : mise à jour via git pull."
  lucky_run git -C "$REPO_ROOT" pull --ff-only
  log_info "Ré-application des configs (install_profile)..."
  PROFILE_ARGS=("--yes")
  [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]] && PROFILE_ARGS+=("--dry-run")
  bash "${REPO_ROOT}/${OS_NAME}/install_profile.sh" "${PROFILE_ARGS[@]}"
  lucky_write_version_marker "$LATEST"
  echo ""
  log_ok "Mise à jour terminée ($LATEST)."
  exit "$LUCKY_EXIT_OK"
fi

# --- Chemin 2 : installation par archive ----------------------------------
bundle="lucky_terminal-${OS_NAME}-v${LATEST}.tar.gz"
prefix="lucky_terminal-${OS_NAME}-v${LATEST}"
base_url="https://github.com/mvnuel9/lucky_terminal/releases/download/v${LATEST}"

tmp_dir="$(mktemp -d -t lucky-update-XXXXXX)"
# shellcheck disable=SC2064
trap "rm -rf '$tmp_dir'" EXIT

log_info "Téléchargement du bundle $bundle..."
lucky_download "$base_url/$bundle" "$tmp_dir/$bundle"
lucky_download "$base_url/SHA256SUMS" "$tmp_dir/SHA256SUMS"

if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
  log_info "[dry-run] vérification SHA256 + extraction + install_profile."
  log_ok "(dry-run) Mise à jour $INSTALLED -> $LATEST simulée."
  exit "$LUCKY_EXIT_OK"
fi

expected="$(grep "  ${bundle}$" "$tmp_dir/SHA256SUMS" | awk '{print $1}')"
[[ -n "$expected" ]] || die "Somme SHA256 introuvable pour $bundle dans SHA256SUMS." "$LUCKY_EXIT_GENERIC"
lucky_verify_sha256 "$tmp_dir/$bundle" "$expected"

tar -xzf "$tmp_dir/$bundle" -C "$tmp_dir"
log_info "Ré-application des configs (install_profile)..."
bash "$tmp_dir/$prefix/${OS_NAME}/install_profile.sh" --yes

lucky_write_version_marker "$LATEST"

echo ""
log_ok "Mise à jour terminée ($LATEST)."
