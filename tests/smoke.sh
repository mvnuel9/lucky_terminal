#!/usr/bin/env bash
#
# tests/smoke.sh — Smoke tests Bash pour Lucky Terminal.
#
# Ne fait AUCUN effet de bord : pas d'install, pas de suppression réelle, pas
# de téléchargement réseau. Vérifie trois choses :
#
#   1. `bash -n` passe sur chaque script *.sh versionné (syntaxe).
#   2. `<script> --help` renvoie 0 pour chaque script utilisateur de l'OS courant.
#   3. `<script> --dry-run --yes` renvoie 0 sur purge_zsh / uninstall de l'OS courant.
#   4. `theme list|preview|set --dry-run` fonctionne (moteur Oh My Posh).
#   5. Non-régression : install_profile lancé deux fois dans un HOME factice
#      (commandes système simulées), et quelques contrôles statiques.
#
# Usage :
#   ./tests/smoke.sh                          # auto-détection OS
#   ./tests/smoke.sh --os linux               # force linux
#   ./tests/smoke.sh --os macos               # force macos
#   ./tests/smoke.sh --skip-dry-run           # saute l'étape 3
#   ./tests/smoke.sh --verbose                # garde la sortie des scripts
#   ./tests/smoke.sh --help
#
# Exit codes : 0 si tout passe, 1 si au moins un test échoue, 3 si mauvais usage.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
# shellcheck source=../scripts/_common.sh
. "${REPO_ROOT}/scripts/_common.sh"

TARGET_OS=""
SKIP_DRY_RUN=0
SMOKE_VERBOSE=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --os)
      TARGET_OS="${2:-}"
      shift 2
      ;;
    --skip-dry-run)
      SKIP_DRY_RUN=1
      shift
      ;;
    --verbose | -v)
      SMOKE_VERBOSE=1
      shift
      ;;
    --help | -h)
      awk '/^#/{print; next} {exit}' "$0"
      exit "$LUCKY_EXIT_OK"
      ;;
    *)
      log_error "Option inconnue : $1"
      log_info "Voir : $0 --help"
      exit "$LUCKY_EXIT_USAGE"
      ;;
  esac
done

if [[ -z "$TARGET_OS" ]]; then
  TARGET_OS="$(lucky_os)"
fi

log_info "=== Smoke test Bash — OS ciblé : $TARGET_OS ==="

failures=0
total=0

record() {
  local label="$1"
  local rc="$2"
  total=$((total + 1))
  if [[ "$rc" -eq 0 ]]; then
    log_ok "PASS  $label"
  else
    failures=$((failures + 1))
    log_error "FAIL  $label (rc=$rc)"
  fi
}

run_test() {
  # run_test "label" cmd args...
  local label="$1"
  shift
  local rc=0
  if [[ "$SMOKE_VERBOSE" -eq 1 ]]; then
    "$@" || rc=$?
  else
    "$@" >/dev/null 2>&1 || rc=$?
  fi
  record "$label" "$rc"
}

rel_path() {
  # Affiche un chemin relatif à REPO_ROOT, portable sans `realpath --relative-to`.
  local abs="$1"
  case "$abs" in
    "$REPO_ROOT"/*) printf '%s' "${abs#"$REPO_ROOT"/}" ;;
    *) printf '%s' "$abs" ;;
  esac
}

# --- 1) Syntax check sur tous les *.sh versionnés (+ lucky-terminal) --------
log_info "[1/5] bash -n sur les scripts *.sh..."
SH_FILES=()
if command -v git >/dev/null 2>&1 && git -C "$REPO_ROOT" rev-parse >/dev/null 2>&1; then
  while IFS= read -r line; do
    [[ -n "$line" ]] && SH_FILES+=("$REPO_ROOT/$line")
  done < <(git -C "$REPO_ROOT" ls-files '*.sh' 'lucky-terminal')
else
  while IFS= read -r line; do
    [[ -n "$line" ]] && SH_FILES+=("$line")
  done < <(find "$REPO_ROOT" -type f \( -name '*.sh' -o -name 'lucky-terminal' \) -not -path '*/.git/*')
fi

if [[ ${#SH_FILES[@]} -eq 0 ]]; then
  log_warn "Aucun script *.sh détecté — étape 1 ignorée."
else
  for script in "${SH_FILES[@]}"; do
    run_test "bash -n $(rel_path "$script")" bash -n "$script"
  done
fi

# --- 2) --help exit 0 --------------------------------------------------------
log_info "[2/5] --help sur les scripts utilisateur..."

HELP_TARGETS_COMMON=("lucky-terminal" "scripts/lint.sh" "scripts/bundle.sh" "scripts/release.sh" "scripts/doctor.sh" "scripts/rollback.sh" "scripts/update.sh")

case "$TARGET_OS" in
  linux)
    HELP_TARGETS=(
      "${HELP_TARGETS_COMMON[@]}"
      "linux/install.sh"
      "linux/install_powerline.sh"
      "linux/install_terminal.sh"
      "linux/install_profile.sh"
      "linux/uninstall.sh"
      "linux/purge_zsh.sh"
    )
    ;;
  macos)
    HELP_TARGETS=(
      "${HELP_TARGETS_COMMON[@]}"
      "macos/install.sh"
      "macos/install_powerline.sh"
      "macos/install_terminal.sh"
      "macos/install_profile.sh"
      "macos/uninstall.sh"
      "macos/purge_zsh.sh"
    )
    ;;
  *)
    log_warn "OS $TARGET_OS non supporté pour --help — étape 2 ignorée."
    HELP_TARGETS=()
    ;;
esac

for target in ${HELP_TARGETS[@]+"${HELP_TARGETS[@]}"}; do
  if [[ ! -f "${REPO_ROOT}/${target}" ]]; then
    log_warn "SKIP  --help $target (fichier absent)"
    continue
  fi
  run_test "--help $target" bash "${REPO_ROOT}/${target}" --help
done

# --- 3) --dry-run --yes sur purge/uninstall ----------------------------------
if [[ "$SKIP_DRY_RUN" -eq 1 ]]; then
  log_info "[3/5] --dry-run --yes SKIPPED (--skip-dry-run)"
else
  log_info "[3/5] --dry-run --yes sur purge/uninstall..."
  case "$TARGET_OS" in
    linux)
      DRY_TARGETS=(
        "linux/purge_zsh.sh"
        "linux/uninstall.sh"
      )
      ;;
    macos)
      DRY_TARGETS=(
        "macos/purge_zsh.sh"
        "macos/uninstall.sh"
      )
      ;;
    *)
      log_warn "OS $TARGET_OS non supporté pour --dry-run — étape 3 ignorée."
      DRY_TARGETS=()
      ;;
  esac
  for target in ${DRY_TARGETS[@]+"${DRY_TARGETS[@]}"}; do
    if [[ ! -f "${REPO_ROOT}/${target}" ]]; then continue; fi
    run_test "--dry-run --yes $target" bash "${REPO_ROOT}/${target}" --dry-run --yes
  done
fi

# --- 4) theme (moteur Oh My Posh) ------------------------------------------
log_info "[4/5] theme (Oh My Posh)..."

run_test "theme list" bash "${REPO_ROOT}/lucky-terminal" theme list
run_test "theme preview automnale" bash "${REPO_ROOT}/lucky-terminal" theme preview automnale

# `theme set --dry-run` ne doit rien écrire et viser ~/.config/mvnuel/mvnuel.omp.json.
smoke_tmp_home="$(mktemp -d -t lucky-smoke-home-XXXXXX)"
theme_set_out="$(HOME="$smoke_tmp_home" bash "${REPO_ROOT}/lucky-terminal" theme set ocean --dry-run 2>&1)"
theme_set_rc=$?
rm -rf "$smoke_tmp_home"
record "theme set ocean --dry-run" "$theme_set_rc"
if [[ "$theme_set_out" == *"mvnuel.omp.json"* ]]; then
  record "theme set cible ~/.config/mvnuel/mvnuel.omp.json" 0
else
  record "theme set cible ~/.config/mvnuel/mvnuel.omp.json" 1
fi

# --- 5) non-régression (HOME factice) ---------------------------------------
log_info "[5/5] non-régression installation..."

check() {
  # check "label" cmd args... : PASS si la commande réussit.
  local label="$1"
  shift
  local rc=0
  "$@" >/dev/null 2>&1 || rc=$?
  record "$label" "$rc"
}

# shellcheck disable=SC2329  # appelée indirectement par check
count_is() {
  # count_is <attendu> <motif fixe> <fichier>
  [[ "$({ grep -oF -- "$2" "$3" 2>/dev/null || true; } | wc -l | tr -d ' ')" -eq "$1" ]]
}

# shellcheck disable=SC2329  # appelée indirectement par check
no_match() {
  ! grep -qE -- "$1" "${@:2}"
}

check "aliases/functions optionnels dans .zshrc" no_match '^[[:space:]]*source ~/\.(aliases|functions)' \
  "${REPO_ROOT}/linux/configs/.zshrc" "${REPO_ROOT}/macos/configs/.zshrc"
check "Oh My Zsh sans ouverture de zsh (linux)" grep -q '^ *export RUNZSH=no' "${REPO_ROOT}/linux/install_terminal.sh"
check "tableaux vides protégés (Bash 3.2)" no_match 'set -- "\$\{LUCKY_REMAINING_ARGS\[@\]\}"$' \
  "${REPO_ROOT}/lucky-terminal" "${REPO_ROOT}/scripts/update.sh" "${REPO_ROOT}/scripts/rollback.sh"

if [[ "$TARGET_OS" != "$(lucky_os)" ]] || [[ "$TARGET_OS" == "unknown" ]]; then
  log_warn "SKIP  installation factice (OS ciblé différent de l'hôte)"
else
  sandbox="$(mktemp -d -t lucky-smoke-install-XXXXXX)"
  fake_home="$sandbox/home"
  stubs="$sandbox/bin"
  mkdir -p "$stubs" "$fake_home/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting" \
    "$fake_home/.oh-my-zsh/custom/plugins/zsh-autosuggestions"

  # Commandes neutralisées : rien ne doit toucher au système ni au réseau.
  for cmd in chsh zsh curl wget konsole alacritty kitty wezterm xfce4-terminal; do
    printf '#!/bin/sh\nexit 0\n' >"$stubs/$cmd"
  done
  cat >"$stubs/dconf" <<EOF
#!/bin/sh
list="$sandbox/dconf.list"
case "\$1 \$2" in
  "read /org/gnome/terminal/legacy/profiles:/list") cat "\$list" 2>/dev/null || true ;;
  "write /org/gnome/terminal/legacy/profiles:/list") printf '%s\n' "\$3" >"\$list" ;;
  load*) cat >/dev/null ;;
esac
EOF
  chmod +x "$stubs"/*

  run_profile() {
    HOME="$fake_home" PATH="$stubs:/usr/bin:/bin" /bin/bash "${REPO_ROOT}/${TARGET_OS}/install_profile.sh" --yes "$@"
  }

  # oh-my-posh absent (mise à jour depuis v1.x) : son installation doit être prévue.
  omp_out="$(run_profile --dry-run 2>&1)"
  check "install_profile installe oh-my-posh s'il manque" grep -q 'posh-' <<<"$omp_out"

  printf '#!/bin/sh\nexit 0\n' >"$stubs/oh-my-posh"
  chmod +x "$stubs/oh-my-posh"
  printf '%s\n' '# reglage-perso' >"$fake_home/.zshrc"

  run_test "install_profile (1er passage)" run_profile
  run_test "install_profile (2e passage)" run_profile

  backups=("$fake_home"/.zshrc.bak.mvnuel-*)
  check ".zshrc personnel sauvegardé" grep -q 'reglage-perso' "${backups[0]}"
  check "une seule sauvegarde après réinstallation" test "${#backups[@]}" -eq 1 -a -f "${backups[0]}"

  if [[ "$TARGET_OS" == "linux" ]]; then
    check "profil GNOME sans doublon" count_is 1 'fb358fc9-49ea-4252-ad34-1d25c649e633' "$sandbox/dconf.list"
    check "bloc xfce4 sans doublon" count_is 1 '[Configuration]' "$fake_home/.config/xfce4/terminal/terminalrc"
  fi

  run_test "rollback sans argument" env HOME="$fake_home" /bin/bash "${REPO_ROOT}/scripts/rollback.sh"
  rm -rf "$sandbox"
fi

echo ""
if [[ "$failures" -eq 0 ]]; then
  log_ok "Smoke Bash : $total tests, 0 échec."
  exit "$LUCKY_EXIT_OK"
else
  log_error "Smoke Bash : $failures échec(s) sur $total tests."
  exit "$LUCKY_EXIT_GENERIC"
fi
