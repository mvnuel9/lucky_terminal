#!/usr/bin/env bash
# shellcheck disable=SC2034  # signatures utilisées par les scripts appelants
# scripts/_uninstall.sh — Helpers de désinstallation (Linux / macOS).
# À dot-sourcer après _common.sh. Compatible Bash 3.2.
#
# Règle : ne jamais perdre ce que l'utilisateur avait. Un fichier n'est remplacé
# ou supprimé que s'il est reconnu comme celui de Lucky Terminal ; s'il a été
# modifié depuis, une copie <fichier>.before-uninstall-<ts> est gardée.

# Signatures des fichiers livrés (y compris les versions précédentes).
# Volontairement précises : « mvnuel » seul peut figurer dans un chemin perso.
LUCKY_MARK_ZSHRC='Prompt Mvnuel via oh-my-posh|ZSH_THEME="mvnuel-agnoster"|^# Mvnuel — macOS'
LUCKY_MARK_DIRCOLORS='palette Mvnuel'
LUCKY_MARK_VIMRC='^" VIM Configuration Profile|^" Vim — Mvnuel'
LUCKY_MARK_TERMINAL='Thème Mvnuel pour'
LUCKY_MARK_KONSOLE='^Description=Mvnuel'
LUCKY_PROMPT_COMMENT='# Lucky Terminal : prompt oh-my-posh (ajouté par install_profile.sh)'
LUCKY_GNOME_PROFILE='fb358fc9-49ea-4252-ad34-1d25c649e633'

# Confirmation que --yes n'accorde pas : pour ce dont l'origine est inconnue.
lucky_confirm_explicit() {
  [[ "${LUCKY_AUTO_YES:-0}" -ne 1 && "${LUCKY_DRY_RUN:-0}" -ne 1 && -t 0 ]] || return 1
  confirm "$1"
}

_lucky_matches_any() {
  # _lucky_matches_any <fichier> <source>... : identique à l'une des sources.
  local file="$1" src
  shift
  for src in "$@"; do
    if [[ -f "$src" ]] && cmp -s "$file" "$src"; then return 0; fi
  done
  return 1
}

_lucky_is_ours() {
  # _lucky_is_ours <fichier> <motif> <source>...
  local file="$1" mark="$2"
  shift 2
  _lucky_matches_any "$file" "$@" || grep -qE -- "$mark" "$file" 2>/dev/null
}

# Modèle ~/.zshrc d'Oh My Zsh non modifié (hors ligne « export ZSH= »).
_lucky_is_omz_template() {
  local template="$HOME/.oh-my-zsh/templates/zshrc.zsh-template"
  [[ -f "$template" ]] \
    && cmp -s <(sed '/^ *export ZSH=/d' "$1") <(sed '/^ *export ZSH=/d' "$template")
}

# lucky_restore_or_remove <fichier> <motif> <source>...
# Restaure la sauvegarde .bak.mvnuel-* la plus récente qui ne vient pas de
# Lucky Terminal ; sans sauvegarde de ce type, supprime le fichier.
lucky_restore_or_remove() {
  local dest="$1" mark="$2"
  shift 2
  [[ -f "$dest" ]] || return 0
  if ! _lucky_is_ours "$dest" "$mark" "$@"; then
    log_info "    $dest n'est pas celui de Lucky Terminal — conservé."
    return 0
  fi

  local bak original=""
  for bak in "$dest".bak.mvnuel-*; do # ordre chronologique
    [[ -f "$bak" ]] || continue
    _lucky_is_ours "$bak" "$mark" "$@" && continue
    # Anciennes installations : le modèle Oh My Zsh a pu être sauvegardé à la
    # place du vrai fichier, renommé .pre-oh-my-zsh par son installeur.
    if [[ -f "$dest.pre-oh-my-zsh" ]] && _lucky_is_omz_template "$bak"; then continue; fi
    original="$bak"
  done
  if [[ -z "$original" && -f "$dest.pre-oh-my-zsh" ]] \
    && ! _lucky_is_ours "$dest.pre-oh-my-zsh" "$mark" "$@"; then
    original="$dest.pre-oh-my-zsh"
  fi

  if ! _lucky_matches_any "$dest" "$@"; then
    local keep
    keep="$dest.before-uninstall-$(date +%Y%m%d-%H%M%S)"
    lucky_run cp "$dest" "$keep"
    log_info "    $dest a été modifié depuis l'installation : copie dans $keep"
  fi
  if [[ -n "$original" ]]; then
    log_info "    restauration : $original -> $dest"
    lucky_run cp "$original" "$dest"
  else
    log_info "    suppression : $dest"
    lucky_run rm -f "$dest"
  fi
}

lucky_restore_zshrc() {
  lucky_restore_or_remove "$HOME/.zshrc" "$LUCKY_MARK_ZSHRC" "$1"
}

lucky_remove_powerline_status() {
  command -v pipx >/dev/null 2>&1 || return 0
  pipx list 2>/dev/null | grep -q powerline-status || return 0
  if lucky_state_has pipx_powerline; then
    confirm "Désinstaller powerline-status (pipx) ?" || return 0
  else
    lucky_confirm_explicit "powerline-status (pipx) : origine inconnue. Le désinstaller ?" || {
      log_info "    powerline-status conservé (pipx uninstall powerline-status)."
      return 0
    }
  fi
  lucky_run pipx uninstall powerline-status || return 0
  lucky_state_del pipx_powerline
}

# lucky_remove_fonts <dossier du dépôt> <dossier installé>
# Ne retire que les fichiers identiques à ceux du dépôt.
lucky_remove_fonts() {
  local src_dir="$1" dest_dir="$2" src dest
  if lucky_state_has fonts_preexisting; then
    log_info "    polices présentes avant l'installation — conservées."
    lucky_state_del fonts_preexisting
    return 0
  fi
  [[ -d "$dest_dir" ]] || return 0
  confirm "Supprimer les polices Roboto Mono de $dest_dir ?" || return 0
  while IFS= read -r src; do
    dest="$dest_dir/${src#"$src_dir"/}"
    if [[ -f "$dest" ]] && cmp -s "$src" "$dest"; then
      lucky_run rm -f "$dest"
    fi
  done < <(find "$src_dir" -type f)
  local dir="$dest_dir/RobotoMono"
  [[ -d "$dir" ]] || dir="$dest_dir"
  if [[ "${LUCKY_DRY_RUN:-0}" -ne 1 ]]; then
    rmdir "$dir" 2>/dev/null || true
  fi
  if command -v fc-cache >/dev/null 2>&1; then
    lucky_run fc-cache -f "$HOME/.fonts" || true
  fi
}

# Retire le profil « Mvnuel » de GNOME Terminal sans toucher aux autres.
lucky_remove_gnome_profile() {
  command -v dconf >/dev/null 2>&1 || return 0
  local base="/org/gnome/terminal/legacy/profiles:" list rest="" uuid default previous
  list="$(dconf read "$base/list" 2>/dev/null || true)"
  default="$(dconf read "$base/default" 2>/dev/null || true)"
  if [[ "$list" != *"$LUCKY_GNOME_PROFILE"* && "$default" != *"$LUCKY_GNOME_PROFILE"* ]]; then
    lucky_state_del gnome_default
    return 0
  fi
  for uuid in $(printf '%s' "$list" | tr -d "[]'," | tr -s ' '); do
    [[ "$uuid" == "$LUCKY_GNOME_PROFILE" || "$uuid" == "@as" ]] && continue
    rest="${rest:+$rest, }'$uuid'"
  done

  log_info "    GNOME Terminal : retrait du profil « Mvnuel »."
  if [[ -n "$rest" ]]; then
    lucky_run dconf write "$base/list" "[$rest]"
  else
    lucky_run dconf reset "$base/list"
  fi
  if [[ "$default" == *"$LUCKY_GNOME_PROFILE"* ]]; then
    previous="$(lucky_state_get gnome_default)"
    if [[ -n "$previous" && "$previous" != "unset" ]]; then
      lucky_run dconf write "$base/default" "$previous"
    else
      lucky_run dconf reset "$base/default"
    fi
  fi
  lucky_run dconf reset -f "$base/:$LUCKY_GNOME_PROFILE/"
  lucky_state_del gnome_default
}

# Retire de terminalrc le bloc ajouté, et lui seul.
lucky_remove_xfce_block() {
  local block="$1" rc="$HOME/.config/xfce4/terminal/terminalrc" tmp
  [[ -f "$rc" ]] || return 0
  grep -qF 'Thème Mvnuel pour xfce4-terminal' "$rc" || return 0
  tmp="$(mktemp -t lucky-xfce-XXXXXX)"
  if awk '
    NR == FNR { b[++n] = $0; next }
    { l[++m] = $0 }
    END {
      for (i = 1; i + n - 1 <= m; i++) {
        for (j = 1; j <= n && l[i + j - 1] == b[j]; j++) {}
        if (j > n) break
      }
      if (i + n - 1 > m) exit 1
      for (k = 1; k <= m; k++) if (k < i || k >= i + n) print l[k]
    }' "$block" "$rc" >"$tmp"; then
    log_info "    xfce4-terminal : retrait des couleurs Mvnuel de $rc"
    if [[ ! -s "$tmp" ]] && ! ls "$rc".bak.mvnuel-* >/dev/null 2>&1; then
      lucky_run rm -f "$rc"
    else
      lucky_run cp "$tmp" "$rc"
    fi
  else
    log_warn "Bloc Mvnuel modifié dans $rc — retirez-le à la main."
  fi
  rm -f "$tmp"
}

# Retire les lignes ajoutées à ~/.bashrc ou config.fish.
lucky_strip_prompt_lines() {
  local file="$1" tmp
  [[ -f "$file" ]] || return 0
  grep -qF -- "$LUCKY_PROMPT_COMMENT" "$file" || return 0
  log_info "    retrait de l'initialisation oh-my-posh de $file"
  tmp="$(mktemp -t lucky-rc-XXXXXX)"
  awk -v mark="$LUCKY_PROMPT_COMMENT" '
    skip { skip = 0; if (index($0, "oh-my-posh init")) next }
    $0 == mark { skip = 1; blank = 0; next }
    { if (blank) print ""; blank = 0 }
    $0 == "" { blank = 1; next }
    { print }
    END { if (blank) print "" }
  ' "$file" >"$tmp"
  # Fichier vide et jamais sauvegardé : il a été créé par l'installation.
  if [[ ! -s "$tmp" ]] && ! ls "$file".bak.mvnuel-* >/dev/null 2>&1; then
    lucky_run rm -f "$file"
  else
    lucky_run cp "$tmp" "$file"
  fi
  rm -f "$tmp"
}

# Shell de connexion : revient à celui noté à l'installation (Linux).
lucky_restore_shell() {
  local current previous
  current="$(getent passwd "$(id -un)" 2>/dev/null | cut -d: -f7 || true)"
  current="${current:-${SHELL:-}}"
  previous="$(lucky_state_get shell_before)"
  [[ "$current" == */zsh ]] || {
    lucky_state_del shell_before
    return 0
  }
  if [[ -n "$previous" ]]; then
    confirm "Rétablir le shell de connexion précédent ($previous) ?" || return 0
  else
    previous="$(command -v bash)"
    lucky_confirm_explicit "Shell précédent inconnu. Passer à $previous ?" || {
      log_info "    shell de connexion conservé ($current)."
      return 0
    }
  fi
  if lucky_run chsh -s "$previous"; then
    lucky_state_del shell_before
  else
    log_warn "chsh a échoué — exécutez : chsh -s $previous"
  fi
}

# lucky_remove_ohmyzsh <dossier configs de la plateforme>
lucky_remove_ohmyzsh() {
  local configs="$1" omz="$HOME/.oh-my-zsh" name theme
  # Modèle vide créé par l'installation : retiré s'il n'a pas été rempli.
  for name in aliases functions; do
    if lucky_state_has "${name}_created" && [[ -f "$HOME/.$name" && ! -s "$HOME/.$name" ]]; then
      lucky_run rm -f "$HOME/.$name"
    fi
    lucky_state_del "${name}_created"
  done

  if [[ ! -d "$omz" ]]; then
    lucky_state_del omz
    lucky_state_del plugin_zsh-syntax-highlighting
    lucky_state_del plugin_zsh-autosuggestions
    return 0
  fi

  # Thème zsh copié par les versions 1.x, retiré s'il est intact.
  theme="$omz/custom/themes/mvnuel-agnoster.zsh-theme"
  if [[ -f "$theme" ]] && _lucky_matches_any "$theme" "$configs/mvnuel-agnoster.zsh-theme" \
    "$configs"/../../themes/*/*.zsh-theme; then
    lucky_run rm -f "$theme"
  fi

  # Pas de tools/uninstall.sh d'Oh My Zsh : il réécrirait ~/.zshrc et le shell.
  if lucky_state_has omz; then
    confirm "Supprimer Oh My Zsh (~/.oh-my-zsh), installé par Lucky Terminal ?" || return 0
  else
    lucky_confirm_explicit "Oh My Zsh : installé avant Lucky Terminal ou origine inconnue. Le supprimer ?" || {
      log_info "    Oh My Zsh conservé (purge complète : purge_zsh.sh)."
      for name in zsh-syntax-highlighting zsh-autosuggestions; do
        lucky_state_has "plugin_$name" || continue
        confirm "Supprimer le plug-in $name, installé par Lucky Terminal ?" || continue
        lucky_run rm -rf "$omz/custom/plugins/$name"
        lucky_state_del "plugin_$name"
      done
      return 0
    }
  fi
  lucky_run rm -rf "$omz"
  lucky_state_del omz
  lucky_state_del plugin_zsh-syntax-highlighting
  lucky_state_del plugin_zsh-autosuggestions
}

# oh-my-posh n'est retiré que si l'installation l'a posé, et sur confirmation.
lucky_remove_ohmyposh() {
  local bin="$HOME/.local/bin/oh-my-posh"
  if [[ ! -f "$bin" ]]; then
    lucky_state_del omp_sha
    return 0
  fi
  if ! lucky_state_has omp_sha; then
    log_info "    oh-my-posh conservé : rien n'indique que Lucky Terminal l'a installé."
    log_info "    Pour le retirer vous-même : rm $bin"
    return 0
  fi
  if [[ "$(lucky_sha256 "$bin")" == "$(lucky_state_get omp_sha)" ]]; then
    confirm "Supprimer oh-my-posh ($bin), installé par Lucky Terminal ?" || return 0
  else
    lucky_confirm_explicit "oh-my-posh a changé depuis l'installation. Le supprimer ?" || {
      log_info "    oh-my-posh conservé (modifié depuis l'installation) : $bin"
      return 0
    }
  fi
  lucky_run rm -f "$bin"
  lucky_state_del omp_sha
}

# lucky_remove_mvnuel_dir <racine du dépôt>
lucky_remove_mvnuel_dir() {
  local root="$1" dir="$HOME/.config/mvnuel" file
  [[ -d "$dir" ]] || return 0
  # Un thème retouché à la main est conservé.
  for file in "$dir"/mvnuel.omp.json "$dir"/mvnuel.omp.json.bak.mvnuel-*; do
    [[ -f "$file" ]] || continue
    if _lucky_matches_any "$file" "$root"/themes/*/*.omp.json; then
      lucky_run rm -f "$file"
    else
      log_info "    thème personnalisé conservé : $file"
    fi
  done
  lucky_run rm -f "$dir/theme" "$dir/version" "$dir/last-update-check"
  if [[ "${LUCKY_DRY_RUN:-0}" -ne 1 ]]; then
    # Le journal reste tant qu'il décrit des éléments que vous avez gardés.
    rmdir "$dir" 2>/dev/null || true
  fi
}

# macOS : retire le profil Terminal.app et rétablit le profil par défaut.
lucky_remove_terminal_app_profile() {
  local name="$1" prefs="$HOME/Library/Preferences/com.apple.Terminal.plist"
  [[ -f "$prefs" ]] && command -v python3 >/dev/null 2>&1 || return 0
  if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
    log_info "[dry-run] retrait du profil Terminal.app « $name » de $prefs"
    return 0
  fi
  python3 - "$prefs" "$name" "$(lucky_state_get terminal_profile)" \
    "$(lucky_state_get terminal_default)" "$(lucky_state_get terminal_startup)" <<'PY'
import os
import plistlib
import sys

path, name, created, default, startup = sys.argv[1:6]
with open(path, "rb") as f:
    prefs = plistlib.load(f)

for key, previous in (("Default Window Settings", default),
                      ("Startup Window Settings", startup)):
    if prefs.get(key) != name:
        continue
    if previous and previous != "unset":
        prefs[key] = previous
    elif created == "created":
        del prefs[key]

if created == "created":
    prefs.get("Window Settings", {}).pop(name, None)
else:
    print("    Profil Terminal.app d'origine inconnue : conservé.")

if not prefs.get("Window Settings"):
    prefs.pop("Window Settings", None)
if prefs:
    with open(path, "wb") as f:
        plistlib.dump(prefs, f, fmt=plistlib.FMT_BINARY)
else:
    os.remove(path)  # créé par l'installation : plus rien dedans
PY
  lucky_state_del terminal_profile
  lucky_state_del terminal_default
  lucky_state_del terminal_startup
}
