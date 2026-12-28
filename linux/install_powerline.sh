#!/usr/bin/env bash
#
# Étape 1/3 Linux : installe les polices Powerline (dépendances selon le
# gestionnaire apt/dnf/pacman/zypper) et, en option, powerline-status + Vim.
#
# Usage : depuis la racine du dépôt —  ./linux/install_powerline.sh
#
# Variables d'environnement (avancé) :
#   MVNUEL_VIM_POWERLINE       "1" pour installer powerline-status (pipx) + la
#                              config Vim (~/.vimrc). Défaut : "0" (désactivé).
#   POWERLINE_STATUS_VERSION   Version pipx (défaut : vide = dernière).
#                              Ex. 2.8.4 pour épingler : `pipx install powerline-status==2.8.4`.
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../scripts/_common.sh
. "${SCRIPT_DIR}/../scripts/_common.sh"

parse_common_args "$@"
for arg in ${LUCKY_REMAINING_ARGS[@]+"${LUCKY_REMAINING_ARGS[@]}"}; do
  case "$arg" in
    --help | -h)
      awk '/^#/{print; next} {exit}' "$0"
      exit 0
      ;;
    *) log_warn "Option inconnue ignorée : $arg" ;;
  esac
done

PKG_MANAGER="$(lucky_pkg_manager)"
DISTRO="$(lucky_distro)"
[[ "$PKG_MANAGER" != "unknown" ]] || die "Gestionnaire de paquets introuvable (apt/dnf/pacman/zypper). Distribution détectée : $DISTRO." "$LUCKY_EXIT_UNSUPPORTED_OS"

log_info "=== Installation Powerline (Linux / $DISTRO) ==="

MVNUEL_VIM_POWERLINE="${MVNUEL_VIM_POWERLINE:-0}"

# Polices déjà là avant toute installation : la désinstallation les laissera.
if [[ -d "$HOME/.fonts/RobotoMono" ]] && ! lucky_was_installed; then
  lucky_state_set fonts_preexisting
fi

log_info "[1/4] Installation des polices via $PKG_MANAGER (dépendances Python si support Vim)..."
case "$PKG_MANAGER" in
  apt)
    if [[ "$MVNUEL_VIM_POWERLINE" == "1" ]]; then
      lucky_pkg_install python3-full python3-pip pipx fonts-powerline
    else
      lucky_pkg_install fonts-powerline
    fi
    ;;
  dnf)
    if [[ "$MVNUEL_VIM_POWERLINE" == "1" ]]; then
      lucky_pkg_install python3 python3-pip pipx powerline-fonts
    else
      lucky_pkg_install powerline-fonts
    fi
    ;;
  pacman)
    if [[ "$MVNUEL_VIM_POWERLINE" == "1" ]]; then
      lucky_pkg_install python python-pip python-pipx powerline-fonts
    else
      lucky_pkg_install powerline-fonts
    fi
    ;;
  zypper)
    if [[ "$MVNUEL_VIM_POWERLINE" == "1" ]]; then
      lucky_pkg_install python3 python3-pip python3-pipx powerline-fonts
    else
      lucky_pkg_install powerline-fonts
    fi
    ;;
  *) die "Gestionnaire non géré : $PKG_MANAGER" "$LUCKY_EXIT_UNSUPPORTED_OS" ;;
esac

if [[ "$MVNUEL_VIM_POWERLINE" == "1" ]]; then
  log_info "[2/4] Configuration de pipx (PATH utilisateur)..."
  lucky_run pipx ensurepath

  export PATH="$HOME/.local/bin:$PATH"

  log_info "    Installation de powerline-status via pipx..."
  had_powerline=0
  if pipx list 2>/dev/null | grep -q powerline-status; then had_powerline=1; fi
  POWERLINE_STATUS_VERSION="${POWERLINE_STATUS_VERSION:-}"
  if [[ -n "$POWERLINE_STATUS_VERSION" ]]; then
    log_info "    version épinglée : $POWERLINE_STATUS_VERSION"
    lucky_run pipx install "powerline-status==$POWERLINE_STATUS_VERSION"
  else
    lucky_run pipx install powerline-status
  fi
  [[ "$had_powerline" -eq 1 ]] || lucky_state_set pipx_powerline
else
  log_info "[2/4] Support Vim désactivé (MVNUEL_VIM_POWERLINE=0) — pipx + powerline-status ignorés."
fi

log_info "[3/4] Copie des polices dans ~/.fonts..."
lucky_run mkdir -p "$HOME/.fonts"
lucky_run cp -a "${SCRIPT_DIR}/fonts/." "$HOME/.fonts/"
if command -v fc-cache >/dev/null 2>&1; then
  lucky_run fc-cache -fv "$HOME/.fonts/"
else
  log_warn "fc-cache introuvable — le cache des polices ne sera pas rafraîchi."
fi

log_info "[4/4] Configuration Vim (~/.vimrc)..."
if [[ "$MVNUEL_VIM_POWERLINE" == "1" ]]; then
  lucky_backup_copy "${SCRIPT_DIR}/configs/.vimrc" "$HOME/.vimrc"
else
  log_info "    ignorée (MVNUEL_VIM_POWERLINE=0)."
fi

echo ""
log_ok "Étape Powerline terminée."
log_info "Pense à redémarrer le terminal et à sélectionner une police Powerline."
