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
#                                 Défaut : automnale.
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
    lucky_state_set "plugin_${name}"
  fi
}
clone_omz_plugin "https://github.com/zsh-users/zsh-syntax-highlighting.git" "$ZSH_SYNTAX_HIGHLIGHTING_REF"
clone_omz_plugin "https://github.com/zsh-users/zsh-autosuggestions.git" "$ZSH_AUTOSUGGESTIONS_REF"

lucky_ensure_ohmyposh

log_info "[2/3] Copie des configs (.zshrc, dircolors, thème Oh My Posh)..."
lucky_install_zshrc "${CONFIGS}/.zshrc"
lucky_backup_copy "${CONFIGS}/dircolors" "${HOME}/.dircolors"

# Thème Oh My Posh : LUCKY_THEME, sinon le thème actif, sinon automnale.
LUCKY_THEME="${LUCKY_THEME:-$(lucky_active_theme)}"
theme_src="${SCRIPT_DIR}/../themes/${LUCKY_THEME}/${LUCKY_THEME}.omp.json"
if [[ ! -f "$theme_src" ]]; then
  log_warn "LUCKY_THEME=$LUCKY_THEME introuvable : $theme_src (repli sur automnale)."
  LUCKY_THEME="automnale"
  theme_src="${SCRIPT_DIR}/../themes/${LUCKY_THEME}/${LUCKY_THEME}.omp.json"
fi
log_info "    Thème : $LUCKY_THEME"
theme_dest_dir="$HOME/.config/mvnuel"
lucky_run mkdir -p "$theme_dest_dir"
# Sauvegarde un thème retouché à la main avant de le remplacer.
lucky_backup_copy "$theme_src" "$theme_dest_dir/mvnuel.omp.json"
if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
  log_info "[dry-run] marqueur de thème : $LUCKY_THEME -> $theme_dest_dir/theme"
else
  printf '%s\n' "$LUCKY_THEME" >"$theme_dest_dir/theme"
fi

log_info "[3/3] Profils de terminaux (GNOME, Konsole, xfce4-terminal, Alacritty, Kitty, WezTerm)..."

# GNOME Terminal (dconf)
if command -v dconf >/dev/null 2>&1; then
  log_info "    GNOME Terminal : application du profil « Mvnuel » via dconf..."
  if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
    log_info "[dry-run] dconf load/write sur /org/gnome/terminal/legacy/profiles:/"
  else
    previous_default="$(dconf read /org/gnome/terminal/legacy/profiles:/default || true)"
    if [[ "$previous_default" != *fb358fc9-49ea-4252-ad34-1d25c649e633* ]]; then
      lucky_state_set gnome_default "${previous_default:-unset}"
    fi
    dconf load /org/gnome/terminal/legacy/profiles:/:fb358fc9-49ea-4252-ad34-1d25c649e633/ <"${CONFIGS}/terminal_profile.dconf"

    add_list_id=fb358fc9-49ea-4252-ad34-1d25c649e633
    old_list=$(dconf read /org/gnome/terminal/legacy/profiles:/list | tr -d "]")
    if [[ "$old_list" != *"'$add_list_id'"* ]]; then
      # Liste absente ou vide ("@as []") : on repart d'une liste neuve.
      if [[ "$old_list" != *"'"* ]]; then
        front_list="["
      else
        front_list="$old_list, "
      fi
      dconf write /org/gnome/terminal/legacy/profiles:/list "$front_list'$add_list_id']"
    fi
    dconf write /org/gnome/terminal/legacy/profiles:/default "'$add_list_id'"
  fi
else
  log_info "    GNOME Terminal : non détecté (dconf absent) — ignoré."
fi

# Konsole (KDE)
if command -v konsole >/dev/null 2>&1; then
  log_info "    Konsole : installation du colorscheme Mvnuel..."
  lucky_backup_copy "${CONFIGS}/Mvnuel.colorscheme" "$HOME/.local/share/konsole/Mvnuel.colorscheme"
else
  log_info "    Konsole : non détecté — ignoré."
fi

# xfce4-terminal
if command -v xfce4-terminal >/dev/null 2>&1; then
  log_info "    xfce4-terminal : ajout des couleurs Mvnuel à terminalrc..."
  xfce_rc="$HOME/.config/xfce4/terminal/terminalrc"
  if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
    log_info "[dry-run] sauvegarde + append de ${CONFIGS}/xfce4-terminal.rc vers $xfce_rc"
  elif grep -qF 'Thème Mvnuel pour xfce4-terminal' "$xfce_rc" 2>/dev/null; then
    log_info "    couleurs déjà présentes dans $xfce_rc"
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
  lucky_backup_copy "${CONFIGS}/alacritty-mvnuel.toml" "$HOME/.config/alacritty/alacritty.toml"
else
  log_info "    Alacritty : non détecté — ignoré."
fi

# Kitty
if command -v kitty >/dev/null 2>&1; then
  log_info "    Kitty : installation du thème Mvnuel..."
  lucky_backup_copy "${CONFIGS}/kitty-mvnuel.conf" "$HOME/.config/kitty/kitty.conf"
else
  log_info "    Kitty : non détecté — ignoré."
fi

# WezTerm
if command -v wezterm >/dev/null 2>&1; then
  log_info "    WezTerm : installation du thème Mvnuel..."
  lucky_backup_copy "${CONFIGS}/wezterm-mvnuel.lua" "$HOME/.config/wezterm/wezterm.lua"
else
  log_info "    WezTerm : non détecté — ignoré."
fi

# --- Shells additionnels (Bash / Fish, opt-in) ---------------------------
# MVNUEL_ENABLE_BASH=1 / MVNUEL_ENABLE_FISH=1 : configure le prompt oh-my-posh
# pour ces shells. Le shell de connexion reste zsh (bascule ci-dessous).
if [[ "${MVNUEL_ENABLE_BASH:-0}" == "1" ]]; then
  if command -v bash >/dev/null 2>&1; then
    log_info "    Bash : initialisation oh-my-posh ajoutée à ~/.bashrc..."
    # SC2016 : la ligne est écrite littéralement dans ~/.bashrc (non évaluée ici).
    # shellcheck disable=SC2016
    bash_line='eval "$(oh-my-posh init bash --config ~/.config/mvnuel/mvnuel.omp.json)"'
    if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
      log_info "[dry-run] append à $HOME/.bashrc : $bash_line"
    else
      [[ -f "$HOME/.bashrc" ]] && lucky_run cp "$HOME/.bashrc" "$HOME/.bashrc.bak.mvnuel-$(date +%Y%m%d-%H%M%S)"
      if ! grep -qF 'oh-my-posh init bash' "$HOME/.bashrc" 2>/dev/null; then
        {
          echo ""
          echo "# Lucky Terminal : prompt oh-my-posh (ajouté par install_profile.sh)"
          echo "$bash_line"
        } >>"$HOME/.bashrc"
      fi
      log_info "    ~/.bashrc configuré."
    fi
  else
    log_warn "MVNUEL_ENABLE_BASH=1 mais bash introuvable — ignoré."
  fi
fi

if [[ "${MVNUEL_ENABLE_FISH:-0}" == "1" ]]; then
  if command -v fish >/dev/null 2>&1; then
    log_info "    Fish : initialisation oh-my-posh ajoutée à ~/.config/fish/config.fish..."
    fish_line='oh-my-posh init fish --config ~/.config/mvnuel/mvnuel.omp.json | source'
    if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
      log_info "[dry-run] append à $HOME/.config/fish/config.fish : $fish_line"
    else
      [[ -f "$HOME/.config/fish/config.fish" ]] && lucky_run cp "$HOME/.config/fish/config.fish" "$HOME/.config/fish/config.fish.bak.mvnuel-$(date +%Y%m%d-%H%M%S)"
      lucky_run mkdir -p "$HOME/.config/fish"
      if ! grep -qF 'oh-my-posh init fish' "$HOME/.config/fish/config.fish" 2>/dev/null; then
        {
          echo "# Lucky Terminal : prompt oh-my-posh (ajouté par install_profile.sh)"
          echo "$fish_line"
        } >>"$HOME/.config/fish/config.fish"
      fi
      log_info "    ~/.config/fish/config.fish configuré."
    fi
  else
    log_warn "MVNUEL_ENABLE_FISH=1 mais fish introuvable — ignoré."
  fi
fi

log_info "[+] Bascule du shell par défaut vers zsh..."
previous_shell="$(getent passwd "$(id -un)" 2>/dev/null | cut -d: -f7 || true)"
previous_shell="${previous_shell:-${SHELL:-}}"
if [[ "$previous_shell" == */zsh ]]; then
  # chsh demande le mot de passe : inutile à chaque mise à jour.
  log_info "    zsh est déjà le shell par défaut."
else
  if [[ -n "$previous_shell" ]]; then
    lucky_state_set shell_before "$previous_shell"
  fi
  lucky_run chsh -s "$(command -v zsh)"
fi

echo ""
log_ok "Étape Profil terminée."
log_info "Ouvre un nouveau terminal : le thème Mvnuel devrait apparaître."
