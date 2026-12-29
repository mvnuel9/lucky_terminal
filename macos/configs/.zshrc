# Mvnuel — macOS (fichier source : macos/configs/.zshrc)
# Copié vers ~/.zshrc par macos/install.sh

# If you come from bash you might have to change your $PATH.
# export PATH=$HOME/bin:/usr/local/bin:$PATH

# Path to your oh-my-zsh installation.
  export ZSH=~/.oh-my-zsh

# oh-my-posh (moteur de prompt unifié) est installé dans ~/.local/bin.
export PATH="$HOME/.local/bin:$PATH"

# Afficher le venv dans le thème (segment Powerline)
export VIRTUAL_ENV_DISABLE_PROMPT=1

# Le prompt est géré par oh-my-posh (voir l'appel `oh-my-posh init zsh` plus bas),
# pas par un thème Oh My Zsh. Le framework reste utilisé pour les plugins.

plugins=(
  git
  zsh-syntax-highlighting
  zsh-autosuggestions
)

source $ZSH/oh-my-zsh.sh

# Prompt Mvnuel via oh-my-posh (thème copié dans ~/.config/mvnuel/mvnuel.omp.json).
eval "$(oh-my-posh init zsh --config ~/.config/mvnuel/mvnuel.omp.json)"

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

[[ -f ~/.aliases ]] && source ~/.aliases
[[ -f ~/.functions ]] && source ~/.functions

# Vos réglages personnels (PATH, nvm, variables…) : ce fichier est à vous,
# Lucky Terminal ne le remplace ni ne le supprime jamais.
[[ -f ~/.zshrc.local ]] && source ~/.zshrc.local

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

# --- Lucky Terminal : filtrage de l'historique (commandes introuvables) ---
# Opt-in : MVNUEL_FILTER_FAILED_CMDS=1 retire de l'historique les commandes
# terminées par le code 127 (« command not found ») pour ne pas polluer les
# suggestions de zsh-autosuggestions. Ne filtre pas les autres codes d'erreur
# (ex. `grep` sans correspondance renvoie 1 légitimement).
if [[ "${MVNUEL_FILTER_FAILED_CMDS:-0}" == "1" ]]; then
  _mvnuel_filter_failed() {
    local rc=$?
    (( rc == 127 )) || return 0
    local tmp
    tmp="$(mktemp "${TMPDIR:-/tmp}/mvnuel-filter.XXXXXX")" || return 0
    fc -W "$tmp" 2>/dev/null
    if [[ -s "$tmp" ]]; then
      # Supprime la dernière ligne (la commande en échec 127), sans outil externe.
      local lines
      lines=("${(@f)$(<"$tmp")}")
      if (( ${#lines} > 1 )); then
        printf '%s\n' "${lines[@]:0:${#lines[@]}-1}" > "$tmp"
      else
        : > "$tmp"
      fi
      local saved_histfile=$HISTFILE saved_histsize=$HISTSIZE saved_savehist=$SAVEHIST
      fc -p /dev/null 0 0 >/dev/null 2>&1
      HISTFILE=$saved_histfile
      HISTSIZE=$saved_histsize
      SAVEHIST=$saved_savehist
      fc -R "$tmp" 2>/dev/null
      fc -W "$HISTFILE" 2>/dev/null
    fi
    rm -f "$tmp"
  }
  (( ${precmd_functions[(I)_mvnuel_filter_failed]} )) || precmd_functions+=(_mvnuel_filter_failed)
fi

