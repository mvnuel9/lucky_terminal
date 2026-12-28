#!/usr/bin/env bash
#
# Retire ce que macos/install.sh a ajouté et restaure, depuis leurs sauvegardes
# .bak.mvnuel-*, les fichiers que vous aviez avant l'installation. Ce que le
# journal d'installation (~/.config/mvnuel/install-state) n'attribue pas à
# Lucky Terminal (oh-my-posh, Oh My Zsh, plug-ins...) n'est jamais retiré par --yes.
#
# Usage :
#   ./macos/uninstall.sh               # demande confirmation avant les retraits
#   ./macos/uninstall.sh --yes         # sans invite
#   ./macos/uninstall.sh --dry-run     # montre les commandes sans les exécuter
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../scripts/_common.sh
. "${SCRIPT_DIR}/../scripts/_common.sh"
# shellcheck source=../scripts/_uninstall.sh
. "${SCRIPT_DIR}/../scripts/_uninstall.sh"

if [[ "$(lucky_os)" != "macos" ]]; then
  die "Prévu pour macOS." "$LUCKY_EXIT_UNSUPPORTED_OS"
fi

parse_common_args "$@"
for arg in ${LUCKY_REMAINING_ARGS[@]+"${LUCKY_REMAINING_ARGS[@]}"}; do
  case "$arg" in
    --help | -h)
      awk '/^#/{print; next} {exit}' "$0"
      exit 0
      ;;
    *)
      log_warn "Option inconnue ignorée : $arg"
      ;;
  esac
done

log_info "[1/4] powerline-status et ~/.vimrc..."
lucky_remove_powerline_status
lucky_restore_or_remove "$HOME/.vimrc" "$LUCKY_MARK_VIMRC" "${SCRIPT_DIR}/configs/.vimrc"

log_info "[2/4] Polices et Terminal.app..."
lucky_remove_fonts "${SCRIPT_DIR}/fonts/RobotoMono" "$HOME/Library/Fonts/RobotoMono"
lucky_remove_terminal_app_profile "Mvnuel"

log_info "[3/4] Configurations des shells..."
lucky_restore_zshrc "${SCRIPT_DIR}/configs/.zshrc"
lucky_restore_or_remove "$HOME/.dircolors" "$LUCKY_MARK_DIRCOLORS" "${SCRIPT_DIR}/configs/dircolors"
lucky_restore_or_remove "$HOME/.dircolors.terminal" "$LUCKY_MARK_DIRCOLORS" "${SCRIPT_DIR}/configs/dircolors.terminal"

log_info "[4/4] Oh My Zsh, oh-my-posh et ~/.config/mvnuel..."
lucky_remove_ohmyzsh "${SCRIPT_DIR}/configs"
lucky_remove_ohmyposh
lucky_remove_mvnuel_dir "${SCRIPT_DIR}/.."

echo ""
log_ok "Terminé. Fermez tous les terminaux, puis rouvrez-en un."
log_info "iTerm2 : le préréglage de couleurs importé à la main est à retirer dans les préférences."
