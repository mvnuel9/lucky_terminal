#!/usr/bin/env bash
#
# Étape 3/3 Linux : installe les plug-ins Oh My Zsh, le thème Mvnuel,
# les configs ~/.zshrc / ~/.dircolors, et le profil GNOME Terminal (dconf)
# si dconf est disponible (ignoré sinon).
#
# Usage : depuis la racine du dépôt —  ./linux/install_profile.sh
#
# Variables d'environnement (avancé) :
#   ZSH_SYNTAX_HIGHLIGHTING_REF   Ref git (tag/branch) de zsh-syntax-highlighting
#                                 (défaut : master). Ex. 0.8.0 pour épingler.
#   ZSH_AUTOSUGGESTIONS_REF       Ref git de zsh-autosuggestions
#                                 (défaut : master). Ex. v0.7.1 pour épingler.
#   LUCKY_THEME                   Nom d'un thème de themes/ (ex. ocean, foret).
#                                 Vide = thème par défaut (mvnuel-agnoster).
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

CONFIGS="${SCRIPT_DIR}/configs"
ZSH_CUSTOM="${HOME}/.oh-my-zsh/custom/plugins"

[[ -f "${CONFIGS}/.zshrc" ]] || die "Dépôt incomplet : ${CONFIGS}/.zshrc introuvable." "$LUCKY_EXIT_MISSING_FILE"
[[ -d "${HOME}/.oh-my-zsh" ]] || die "Oh My Zsh manquant. Lancez d'abord : ./linux/install_terminal.sh" "$LUCKY_EXIT_MISSING_FILE"

require_cmd git

log_info "=== Installation du profil Mvnuel (Linux) ==="

log_info "[1/3] Plug-ins Oh My Zsh (syntax-highlighting, autosuggestions)..."
lucky_run mkdir -p "${ZSH_CUSTOM}"

ZSH_SYNTAX_HIGHLIGHTING_REF="${ZSH_SYNTAX_HIGHLIGHTING_REF:-master}"
ZSH_AUTOSUGGESTIONS_REF="${ZSH_AUTOSUGGESTIONS_REF:-master}"

clone_omz_plugin() {
  local url="$1"
  local ref="$2"
  local name
  name="$(basename "$url" .git)"
  if [[ -d "${ZSH_CUSTOM}/${name}" ]]; then
    log_info "    ${name} déjà présent — clone ignoré."
  else
    log_info "    clone ${name} @ ${ref}"
    lucky_run git clone --depth=1 --branch "$ref" "$url" "${ZSH_CUSTOM}/${name}"
  fi
}
clone_omz_plugin "https://github.com/zsh-users/zsh-syntax-highlighting.git" "$ZSH_SYNTAX_HIGHLIGHTING_REF"
clone_omz_plugin "https://github.com/zsh-users/zsh-autosuggestions.git" "$ZSH_AUTOSUGGESTIONS_REF"

log_info "[2/3] Copie des configs (.zshrc, dircolors, thème agnoster)..."
lucky_run cp "${CONFIGS}/.zshrc" "${HOME}/.zshrc"
lucky_run cp "${CONFIGS}/dircolors" "${HOME}/.dircolors"
lucky_run cp "${CONFIGS}/mvnuel-agnoster.zsh-theme" "${HOME}/.oh-my-zsh/themes/mvnuel-agnoster.zsh-theme"

# Thème personnalisé via variable d'environnement (LUCKY_THEME).
LUCKY_THEME="${LUCKY_THEME:-}"
if [[ -n "$LUCKY_THEME" ]]; then
  theme_src="${SCRIPT_DIR}/../themes/${LUCKY_THEME}/${LUCKY_THEME}.zsh-theme"
  if [[ -f "$theme_src" ]]; then
    log_info "    Thème personnalisé : $LUCKY_THEME (LUCKY_THEME)"
    lucky_run cp "$theme_src" "${HOME}/.oh-my-zsh/themes/${LUCKY_THEME}.zsh-theme"
    if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
      log_info "[dry-run] ZSH_THEME=\"$LUCKY_THEME\" dans $HOME/.zshrc"
    else
      awk -v theme="$LUCKY_THEME" '
        BEGIN { replaced = 0 }
        /^[[:space:]]*ZSH_THEME=/ { print "ZSH_THEME=\"" theme "\""; replaced = 1; next }
        { print }
        END { if (!replaced) print "ZSH_THEME=\"" theme "\"" }
      ' "${HOME}/.zshrc" >"${HOME}/.zshrc.tmp.mvnuel"
      mv "${HOME}/.zshrc.tmp.mvnuel" "${HOME}/.zshrc"
    fi
  else
    log_warn "LUCKY_THEME=$LUCKY_THEME ignoré : $theme_src introuvable (thème par défaut conservé)."
  fi
fi

# Copie <src> vers <dest> avec sauvegarde de l'existant (.bak.mvnuel-<ts>).
backup_copy() {
  local src="$1" dest="$2"
  if [[ -e "$dest" ]]; then
    local bak="${dest}.bak.mvnuel-$(date +%Y%m%d-%H%M%S)"
    lucky_run cp "$dest" "$bak"
    log_info "    config existante sauvegardée : $bak"
  fi
  lucky_run mkdir -p "$(dirname "$dest")"
  lucky_run cp "$src" "$dest"
}

log_info "[3/3] Profils de terminaux (GNOME, Konsole, xfce4-terminal, Alacritty, Kitty, WezTerm)..."

# GNOME Terminal (dconf)
if command -v dconf >/dev/null 2>&1; then
  log_info "    GNOME Terminal : application du profil « Mvnuel » via dconf..."
  if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
    log_info "[dry-run] dconf load/write sur /org/gnome/terminal/legacy/profiles:/"
  else
    dconf load /org/gnome/terminal/legacy/profiles:/:fb358fc9-49ea-4252-ad34-1d25c649e633/ <"${CONFIGS}/terminal_profile.dconf"

    add_list_id=fb358fc9-49ea-4252-ad34-1d25c649e633
    old_list=$(dconf read /org/gnome/terminal/legacy/profiles:/list | tr -d "]")
    if [[ -z "$old_list" ]]; then
      front_list="["
    else
      front_list="$old_list, "
    fi
    new_list="$front_list'$add_list_id']"
    dconf write /org/gnome/terminal/legacy/profiles:/list "$new_list"
    dconf write /org/gnome/terminal/legacy/profiles:/default "'$add_list_id'"
  fi
else
  log_info "    GNOME Terminal : non détecté (dconf absent) — ignoré."
fi

# Konsole (KDE)
if command -v konsole >/dev/null 2>&1; then
  log_info "    Konsole : installation du colorscheme Mvnuel..."
  backup_copy "${CONFIGS}/Mvnuel.colorscheme" "$HOME/.local/share/konsole/Mvnuel.colorscheme"
else
  log_info "    Konsole : non détecté — ignoré."
fi

# xfce4-terminal
if command -v xfce4-terminal >/dev/null 2>&1; then
  log_info "    xfce4-terminal : ajout des couleurs Mvnuel à terminalrc..."
  xfce_rc="$HOME/.config/xfce4/terminal/terminalrc"
  if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
    log_info "[dry-run] sauvegarde + append de ${CONFIGS}/xfce4-terminal.rc vers $xfce_rc"
  else
    if [[ -f "$xfce_rc" ]]; then
      lucky_run cp "$xfce_rc" "${xfce_rc}.bak.mvnuel-$(date +%Y%m%d-%H%M%S)"
    fi
    lucky_run mkdir -p "$(dirname "$xfce_rc")"
    cat "${CONFIGS}/xfce4-terminal.rc" >>"$xfce_rc"
    log_info "    couleurs ajoutées à $xfce_rc"
  fi
else
  log_info "    xfce4-terminal : non détecté — ignoré."
fi

# Alacritty
if command -v alacritty >/dev/null 2>&1; then
  log_info "    Alacritty : installation du thème Mvnuel..."
  backup_copy "${CONFIGS}/alacritty-mvnuel.toml" "$HOME/.config/alacritty/alacritty.toml"
else
  log_info "    Alacritty : non détecté — ignoré."
fi

# Kitty
if command -v kitty >/dev/null 2>&1; then
  log_info "    Kitty : installation du thème Mvnuel..."
  backup_copy "${CONFIGS}/kitty-mvnuel.conf" "$HOME/.config/kitty/kitty.conf"
else
  log_info "    Kitty : non détecté — ignoré."
fi

# WezTerm
if command -v wezterm >/dev/null 2>&1; then
  log_info "    WezTerm : installation du thème Mvnuel..."
  backup_copy "${CONFIGS}/wezterm-mvnuel.lua" "$HOME/.config/wezterm/wezterm.lua"
else
  log_info "    WezTerm : non détecté — ignoré."
fi

log_info "[+] Bascule du shell par défaut vers zsh..."
lucky_run chsh -s "$(command -v zsh)"

echo ""
log_ok "Étape Profil terminée."
log_info "Ouvre un nouveau terminal : le thème Mvnuel devrait apparaître."
