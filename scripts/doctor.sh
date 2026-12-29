#!/usr/bin/env bash
#
# scripts/doctor.sh — Diagnostic de l'installation Lucky Terminal (Linux / macOS).
#
# Vérifie l'état final de l'installation : shell, Oh My Zsh, plug-ins, thème,
# configs, polices, powerline-status et profil de terminal.
#
# Usage :
#   ./scripts/doctor.sh
#   ./scripts/doctor.sh --report        # écrit aussi un rapport dans logs/
#   ./scripts/doctor.sh --help
#   ./lucky-terminal doctor
#
# Exit codes : 0 = tout est OK (les avertissements ne font pas échouer),
#              1 = au moins un échec détecté.
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
# shellcheck source=./_common.sh
. "${SCRIPT_DIR}/_common.sh"

parse_common_args "$@"
REPORT=0
for arg in ${LUCKY_REMAINING_ARGS[@]+"${LUCKY_REMAINING_ARGS[@]}"}; do
  case "$arg" in
    --report) REPORT=1 ;;
    --help | -h)
      awk '/^#/{print; next} {exit}' "$0"
      exit 0
      ;;
    *) log_warn "Option inconnue ignorée : $arg" ;;
  esac
done

# En mode --report, duplique la sortie dans logs/doctor-<timestamp>.log.
if [[ "$REPORT" -eq 1 ]]; then
  # Installé par paquet, le dossier du projet est en lecture seule.
  log_dir="${REPO_ROOT}/logs"
  [[ -w "$REPO_ROOT" ]] || log_dir="${XDG_STATE_HOME:-$HOME/.local/state}/lucky-terminal/logs"
  mkdir -p "$log_dir"
  report_file="${log_dir}/doctor-$(date +%Y%m%d-%H%M%S).log"
  exec > >(tee -a "$report_file") 2>&1
  log_info "Rapport enregistré dans : $report_file"
fi

OS_NAME="$(lucky_os)"
FAILURES=0
CHECKS=0

pass() {
  CHECKS=$((CHECKS + 1))
  log_ok "$1"
}

fail() {
  CHECKS=$((CHECKS + 1))
  FAILURES=$((FAILURES + 1))
  log_error "$1"
}

warncheck() {
  CHECKS=$((CHECKS + 1))
  log_warn "$1"
}

file_check() {
  # file_check <label> <path>
  local label="$1" path="$2"
  if [[ -e "$path" ]]; then
    pass "$label : présent"
  else
    fail "$label : manquant ($path)"
  fi
}

terminal_check() {
  # terminal_check <label> <bin> <path> [motif]
  # Si <bin> est installé, vérifie que <path> existe (et contient <motif> le cas
  # échéant) ; sinon, le terminal est simplement ignoré (non compté).
  local label="$1" bin="$2" path="$3" motif="${4:-}"
  if ! command -v "$bin" >/dev/null 2>&1; then
    log_info "$label : non détecté — ignoré."
    return 0
  fi
  if [[ -e "$path" ]]; then
    if [[ -z "$motif" ]] || grep -q "$motif" "$path" 2>/dev/null; then
      pass "$label : profil présent"
    else
      fail "$label : profil présent mais incomplet (motif « $motif » introuvable)"
    fi
  else
    fail "$label : profil manquant ($path)"
  fi
}

# --- Vérifications communes (zsh + Oh My Zsh + oh-my-posh + powerline) -----
common_checks() {
  if command -v zsh >/dev/null 2>&1; then
    pass "zsh installé : $(command -v zsh)"
  else
    fail "zsh installé"
  fi

  if command -v oh-my-posh >/dev/null 2>&1; then
    pass "oh-my-posh installé : $(command -v oh-my-posh)"
  else
    fail "oh-my-posh installé (moteur de prompt)"
  fi

  file_check "Oh My Zsh" "$HOME/.oh-my-zsh"
  file_check "Plugin zsh-syntax-highlighting" "$HOME/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting"
  file_check "Plugin zsh-autosuggestions" "$HOME/.oh-my-zsh/custom/plugins/zsh-autosuggestions"
  file_check "Thème Oh My Posh" "$HOME/.config/mvnuel/mvnuel.omp.json"

  if [[ -f "$HOME/.zshrc" ]] && grep -q 'oh-my-posh init' "$HOME/.zshrc" 2>/dev/null; then
    pass "$HOME/.zshrc : présent et initialise oh-my-posh"
  elif [[ -f "$HOME/.zshrc" ]]; then
    fail "$HOME/.zshrc : présent mais n'initialise pas oh-my-posh"
  else
    fail "$HOME/.zshrc : absent"
  fi

  # powerline-status + Vim : optionnels (MVNUEL_VIM_POWERLINE=1). Présence
  # signalée comme info ; absence ne fait pas échouer le diagnostic.
  if command -v pipx >/dev/null 2>&1; then
    if pipx list 2>/dev/null | grep -q powerline-status; then
      log_info "powerline-status : installé (pipx) — support Vim actif."
    else
      log_info "powerline-status : absent — support Vim désactivé (optionnel)."
    fi
  else
    log_info "pipx introuvable — support Vim non vérifié (optionnel)."
  fi

  if [[ -f "$HOME/.vimrc" ]] && grep -q 'powerline/bindings/vim' "$HOME/.vimrc" 2>/dev/null; then
    log_info "$HOME/.vimrc : config Powerline présente (support Vim actif)."
  else
    log_info "$HOME/.vimrc : config Powerline absente (optionnel)."
  fi
}

# --- Linux ---------------------------------------------------------------
linux_checks() {
  # Shell de connexion par défaut.
  local shell_bin
  shell_bin="$(getent passwd "${USER:-}" 2>/dev/null | cut -d: -f7 || true)"
  if [[ -n "$shell_bin" ]] && [[ "$shell_bin" == *zsh* ]]; then
    pass "Shell de connexion par défaut : $shell_bin"
  elif [[ -n "$shell_bin" ]]; then
    fail "Shell de connexion par défaut = zsh (actuel : $shell_bin)"
  else
    warncheck "Impossible de déterminer le shell de connexion (getent absent ?)"
  fi

  file_check "$HOME/.dircolors" "$HOME/.dircolors"

  # Polices (fc-list ou dossier utilisateur).
  local font_ok=1
  if command -v fc-list >/dev/null 2>&1; then
    if fc-list 2>/dev/null | grep -qi "Roboto Mono for Powerline"; then
      font_ok=0
    fi
  fi
  [[ "$font_ok" -eq 0 ]] || [[ -d "$HOME/.fonts/RobotoMono" ]] && font_ok=0
  if [[ "$font_ok" -eq 0 ]]; then
    pass "Polices Roboto Mono for Powerline : détectées"
  else
    fail "Polices Roboto Mono for Powerline : non détectées ($HOME/.fonts/RobotoMono)"
  fi

  # Profils de terminaux. Chaque terminal est vérifié uniquement s'il est
  # installé (les autres sont ignorés, pas comptés comme échec).
  if command -v dconf >/dev/null 2>&1; then
    local profiles
    profiles="$(dconf read /org/gnome/terminal/legacy/profiles:/list 2>/dev/null || true)"
    if [[ "$profiles" == *"fb358fc9-49ea-4252-ad34-1d25c649e633"* ]]; then
      pass "GNOME Terminal : profil « Mvnuel » présent"
    else
      fail "GNOME Terminal : profil « Mvnuel » absent"
    fi
  else
    log_info "GNOME Terminal : non détecté (dconf absent) — ignoré."
  fi

  terminal_check "Konsole" konsole "$HOME/.local/share/konsole/Mvnuel.colorscheme" "Mvnuel"
  terminal_check "xfce4-terminal" xfce4-terminal "$HOME/.config/xfce4/terminal/terminalrc" "ColorPalette"
  terminal_check "Alacritty" alacritty "$HOME/.config/alacritty/alacritty.toml" "1A1210"
  terminal_check "Kitty" kitty "$HOME/.config/kitty/kitty.conf" "1A1210"
  terminal_check "WezTerm" wezterm "$HOME/.config/wezterm/wezterm.lua" "Mvnuel"
}

# --- macOS ---------------------------------------------------------------
macos_checks() {
  # Shell de connexion (zsh par défaut depuis Catalina).
  if [[ -n "${SHELL:-}" ]] && [[ "$SHELL" == *zsh* ]]; then
    pass "Shell de connexion : $SHELL"
  elif [[ -n "${SHELL:-}" ]]; then
    warncheck "Shell de connexion actuel : $SHELL (zsh attendu)"
  else
    warncheck "Variable SHELL vide — shell de connexion non vérifié"
  fi

  file_check "$HOME/.dircolors" "$HOME/.dircolors"
  file_check "$HOME/.dircolors.terminal" "$HOME/.dircolors.terminal"

  # Polices copiées dans ~/Library/Fonts/RobotoMono.
  if [[ -d "$HOME/Library/Fonts/RobotoMono" ]]; then
    pass "Polices : $HOME/Library/Fonts/RobotoMono présent"
  else
    fail "Polices : $HOME/Library/Fonts/RobotoMono absent"
  fi

  # Profil Terminal.app « Mvnuel ».
  if command -v defaults >/dev/null 2>&1; then
    if defaults read com.apple.Terminal 2>/dev/null | grep -qi mvnuel; then
      pass "Profil Terminal.app « Mvnuel » : présent"
    else
      fail "Profil Terminal.app « Mvnuel » : absent"
    fi
  else
    warncheck "defaults introuvable — profil Terminal.app non vérifié"
  fi
}

# --- Exécution -----------------------------------------------------------
log_info "=== Doctor Lucky Terminal — $(uname -s) ==="

case "$OS_NAME" in
  linux)
    common_checks
    linux_checks
    ;;
  macos)
    common_checks
    macos_checks
    ;;
  *)
    log_error "Plateforme non supportée par le doctor Bash (lucky_os = '$OS_NAME')."
    log_info "Windows : utilisez le doctor PowerShell —"
    log_info "  pwsh -NoProfile -ExecutionPolicy Bypass -File windows/doctor.ps1"
    exit "$LUCKY_EXIT_UNSUPPORTED_OS"
    ;;
esac

echo ""
if [[ "$FAILURES" -eq 0 ]]; then
  log_ok "Doctor : $CHECKS vérification(s), 0 échec."
  exit "$LUCKY_EXIT_OK"
else
  log_error "Doctor : $FAILURES échec(s) sur $CHECKS vérifications."
  exit "$LUCKY_EXIT_GENERIC"
fi
