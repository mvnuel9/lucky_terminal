#!/usr/bin/env bash
#
# Désinstalle ce qui a été mis en place par, dans l'ordre :
#   linux/install_powerline.sh → linux/install_terminal.sh → linux/install_profile.sh
#
# Les fichiers que vous aviez avant l'installation sont restaurés depuis leurs
# sauvegardes .bak.mvnuel-*. Ce que le journal d'installation
# (~/.config/mvnuel/install-state) n'attribue pas à Lucky Terminal (oh-my-posh,
# Oh My Zsh, plug-ins, shell...) n'est jamais retiré par --yes.
#
# Usage (depuis la racine du dépôt) :
#   ./linux/uninstall.sh                   # demande confirmation avant actions sensibles
#   ./linux/uninstall.sh --yes             # sans invite (adapté aux scripts)
#   ./linux/uninstall.sh --yes --apt       # désinstalle aussi fonts-powerline (apt)
#   ./linux/uninstall.sh --dry-run         # affiche les commandes sans les exécuter
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../scripts/_common.sh
. "${SCRIPT_DIR}/../scripts/_common.sh"
# shellcheck source=../scripts/_uninstall.sh
. "${SCRIPT_DIR}/../scripts/_uninstall.sh"

APT_PURGE=0
parse_common_args "$@"
for arg in ${LUCKY_REMAINING_ARGS[@]+"${LUCKY_REMAINING_ARGS[@]}"}; do
  case "$arg" in
    --apt) APT_PURGE=1 ;;
    --help | -h)
      awk '/^#/{print; next} {exit}' "$0"
      exit 0
      ;;
    *)
      log_warn "Option inconnue ignorée : $arg"
      ;;
  esac
done

log_info "=== Désinstallation du profil terminal Mvnuel ==="
echo ""

log_info "[1/6] powerline-status et ~/.vimrc..."
lucky_remove_powerline_status
lucky_restore_or_remove "$HOME/.vimrc" "$LUCKY_MARK_VIMRC" "${SCRIPT_DIR}/configs/.vimrc"

log_info "[2/6] Polices (~/.fonts)..."
lucky_remove_fonts "${SCRIPT_DIR}/fonts" "$HOME/.fonts"

log_info "[3/6] Profils de terminaux..."
lucky_remove_gnome_profile
lucky_restore_or_remove "$HOME/.local/share/konsole/Mvnuel.colorscheme" "$LUCKY_MARK_KONSOLE" "${SCRIPT_DIR}/configs/Mvnuel.colorscheme"
lucky_restore_or_remove "$HOME/.config/alacritty/alacritty.toml" "$LUCKY_MARK_TERMINAL" "${SCRIPT_DIR}/configs/alacritty-mvnuel.toml"
lucky_restore_or_remove "$HOME/.config/kitty/kitty.conf" "$LUCKY_MARK_TERMINAL" "${SCRIPT_DIR}/configs/kitty-mvnuel.conf"
lucky_restore_or_remove "$HOME/.config/wezterm/wezterm.lua" "$LUCKY_MARK_TERMINAL" "${SCRIPT_DIR}/configs/wezterm-mvnuel.lua"
lucky_remove_xfce_block "${SCRIPT_DIR}/configs/xfce4-terminal.rc"

log_info "[4/6] Configurations des shells..."
lucky_restore_zshrc "${SCRIPT_DIR}/configs/.zshrc"
lucky_restore_or_remove "$HOME/.dircolors" "$LUCKY_MARK_DIRCOLORS" "${SCRIPT_DIR}/configs/dircolors"
lucky_strip_prompt_lines "$HOME/.bashrc"
lucky_strip_prompt_lines "$HOME/.config/fish/config.fish"
lucky_restore_shell

log_info "[5/6] Oh My Zsh, oh-my-posh et ~/.config/mvnuel..."
lucky_remove_ohmyzsh "${SCRIPT_DIR}/configs"
lucky_remove_ohmyposh
lucky_remove_mvnuel_dir "${SCRIPT_DIR}/.."

if [[ "$APT_PURGE" -eq 1 ]]; then
  log_info "[6/6] Désinstallation des paquets apt (fonts-powerline)..."
  lucky_run sudo apt-get remove -y --auto-remove fonts-powerline || true
  log_info "    (python3-pip, pipx, python3-full n'ont pas été retirés — trop utilisés ailleurs.)"
else
  log_info "[6/6] Paquets apt conservés. Pour retirer fonts-powerline : $0 --yes --apt"
fi

echo ""
log_ok "Terminé. Fermez tous les terminaux, puis rouvrez-en un."
