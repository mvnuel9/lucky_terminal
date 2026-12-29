#!/usr/bin/env bash
#
# Étape 2/3 Linux : installe zsh + Oh My Zsh (script officiel).
#
# Usage : depuis la racine du dépôt —  ./linux/install_terminal.sh
#
# Variables d'environnement (avancé) :
#   OHMYZSH_INSTALL_URL     URL du script installer Oh My Zsh
#                           (défaut : https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)
#   OHMYZSH_INSTALL_SHA256  SHA256 attendu du script (défaut : vide = pas de vérif).
#                           Fortement recommandé en CI/production pour fiabiliser
#                           l'installation face à une modification du script distant.
#   OHMYPOSH_VERSION        Version du binaire oh-my-posh (défaut : v33.6.1).
#   OHMYPOSH_SHA256         SHA256 attendu du binaire (défaut : lu dans checksums.txt).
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

OHMYZSH_INSTALL_URL="${OHMYZSH_INSTALL_URL:-https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh}"
OHMYZSH_INSTALL_SHA256="${OHMYZSH_INSTALL_SHA256:-}"

log_info "=== Installation Zsh + Oh My Zsh (Linux / $DISTRO) ==="

# Paquets selon la distribution : Debian/Ubuntu expose `git-core` (git minimal),
# les autres exposent `git`.
PKGS=()
case "$PKG_MANAGER" in
  apt) PKGS=(git-core zsh curl) ;;
  dnf | pacman | zypper) PKGS=(git zsh curl) ;;
  *) die "Gestionnaire non géré : $PKG_MANAGER" "$LUCKY_EXIT_UNSUPPORTED_OS" ;;
esac
log_info "Installation de ${PKGS[*]} via $PKG_MANAGER..."
lucky_pkg_install "${PKGS[@]}"

if [[ -d "${HOME}/.oh-my-zsh" ]]; then
  # shellcheck disable=SC2088  # message informatif : on affiche le chemin avec ~ pour l'utilisateur
  log_info "~/.oh-my-zsh existe déjà — installation Oh My Zsh ignorée."
else
  log_info "Installation d'Oh My Zsh depuis : $OHMYZSH_INSTALL_URL"
  # Sans ces variables, l'installeur ouvre zsh et bloque les étapes suivantes.
  # Le changement de shell est fait par install_profile.sh.
  export RUNZSH=no
  export CHSH=no
  # Ne pas toucher au ~/.zshrc existant : install_profile.sh le sauvegarde.
  export KEEP_ZSHRC=yes
  had_zshrc=0
  [[ -e "${HOME}/.zshrc" ]] && had_zshrc=1
  tmp_dir="$(mktemp -d -t lucky-ohmyzsh-XXXXXX)"
  # shellcheck disable=SC2064
  trap "rm -rf '$tmp_dir'" EXIT
  installer="$tmp_dir/install.sh"
  lucky_fetch_and_verify "$OHMYZSH_INSTALL_URL" "$installer" "$OHMYZSH_INSTALL_SHA256"
  if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
    log_info "[dry-run] sh \"$installer\""
  else
    sh "$installer"
    lucky_state_set omz
    # Le modèle créé par Oh My Zsh n'est pas un réglage de l'utilisateur.
    [[ "$had_zshrc" -eq 1 ]] || rm -f "${HOME}/.zshrc"
  fi
fi

log_info "Fichiers placeholders pour ~/.zshrc (~/.aliases, ~/.functions)..."
for name in aliases functions; do
  [[ -e "${HOME}/.${name}" ]] || lucky_state_set "${name}_created"
done
lucky_run touch "${HOME}/.aliases" "${HOME}/.functions"

log_info "Installation du moteur de prompt oh-my-posh..."
lucky_install_ohmyposh

echo ""
log_ok "Étape Terminal terminée."
