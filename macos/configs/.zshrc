# Mvnuel — macOS (fichier source : macos/configs/.zshrc)
# Copié vers ~/.zshrc par macos/install.sh

# If you come from bash you might have to change your $PATH.
# export PATH=$HOME/bin:/usr/local/bin:$PATH

# Path to your oh-my-zsh installation.
  export ZSH=~/.oh-my-zsh

# Afficher le venv dans le thème (segment Powerline)
export VIRTUAL_ENV_DISABLE_PROMPT=1

# See https://github.com/robbyrussell/oh-my-zsh/wiki/Themes
ZSH_THEME="mvnuel-agnoster"

plugins=(
  git
  zsh-syntax-highlighting
  zsh-autosuggestions
)

source $ZSH/oh-my-zsh.sh

# ls : palette Mvnuel. GNU coreutils : brew install coreutils
# Terminal.app (macOS < Tahoe) ne gère pas le truecolor → on bascule sur
# ~/.dircolors.terminal (xterm-256) pour éviter le surlignage vert sur les noms
# de dossiers. iTerm2 / autres → ~/.dircolors (truecolor hex).
if [[ "$(uname -s)" == "Darwin" ]] && [[ -d "$(brew --prefix 2>/dev/null)/opt/coreutils" ]]; then
  export PATH="$(brew --prefix)/opt/coreutils/libexec/gnubin:$PATH"
fi
if command -v dircolors >/dev/null 2>&1; then
  if [[ "$TERM_PROGRAM" == "Apple_Terminal" && "$COLORTERM" != (truecolor|24bit) && -f ~/.dircolors.terminal ]]; then
    eval "$(dircolors -b ~/.dircolors.terminal)"
  elif [[ -f ~/.dircolors ]]; then
    eval "$(dircolors -b ~/.dircolors)"
  fi
fi

alias cls="clear"

source ~/.aliases
source ~/.functions

# --- Lucky Terminal : notification de mise à jour (1x/jour, désactivable) ---
_lucky_update_check() {
  [[ "${LUCKY_UPDATE_CHECK:-1}" == "0" ]] && return 0
  command -v curl >/dev/null 2>&1 || return 0
  local marker="$HOME/.config/mvnuel/version"
  local stamp="$HOME/.config/mvnuel/last-update-check"
  [[ -f "$marker" ]] || return 0

  local now installed latest
  now="$(date +%s)"
  if [[ -f "$stamp" ]]; then
    local last
    last="$(tr -d '[:space:]' <"$stamp" 2>/dev/null)"
    if [[ -n "$last" ]] && (( now - last < 86400 )); then
      return 0
    fi
  fi

  installed="$(tr -d '[:space:]' <"$marker" 2>/dev/null)"
  [[ -n "$installed" ]] || return 0

  latest="$(curl -fsSL --connect-timeout 1 --max-time 2 \
    "https://api.github.com/repos/mvnuel9/lucky_terminal/releases/latest" 2>/dev/null \
    | sed -nE 's/.*"tag_name"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/p' \
    | head -1 | sed 's/^v//')"

  mkdir -p "$HOME/.config/mvnuel" 2>/dev/null
  echo "$now" >"$stamp" 2>/dev/null

  [[ -n "$latest" ]] || return 0
  [[ "$installed" != "$latest" ]] || return 0

  echo ""
  echo "[Lucky Terminal] Mise à jour disponible : $installed -> $latest"
  echo "                 Lancez : lucky-terminal update"
}
_lucky_update_check

