#!/usr/bin/env bash
#
# tests/smoke.sh — Smoke tests Bash pour Lucky Terminal.
#
# Ne fait AUCUN effet de bord : pas d'install, pas de suppression réelle, pas
# de téléchargement réseau. Vérifie :
#
#   1. `bash -n` passe sur chaque script *.sh versionné (syntaxe).
#   2. `<script> --help` renvoie 0 pour chaque script utilisateur de l'OS courant.
#   3. `<script> --dry-run --yes` renvoie 0 sur purge_zsh / uninstall de l'OS courant.
#   4. `theme list|preview|set --dry-run` fonctionne (moteur Oh My Posh).
#   5. Non-régression : install_profile lancé deux fois dans un HOME factice
#      (commandes système simulées), et quelques contrôles statiques.
#   6. Installation complète puis désinstallation dans un HOME factice : les
#      fichiers et réglages présents avant l'installation doivent revenir.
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
log_info "[1/6] bash -n sur les scripts *.sh..."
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
log_info "[2/6] --help sur les scripts utilisateur..."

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
  log_info "[3/6] --dry-run --yes SKIPPED (--skip-dry-run)"
else
  log_info "[3/6] --dry-run --yes sur purge/uninstall..."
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
log_info "[4/6] theme (Oh My Posh)..."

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
log_info "[5/6] non-régression installation..."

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

# shellcheck disable=SC2329  # appelée indirectement par check
ps1_have_bom() {
  # Windows PowerShell 5.1 lit en ANSI tout script non ASCII dépourvu de BOM.
  local file
  while IFS= read -r file; do
    LC_ALL=C grep -q $'[\x80-\xff]' "${REPO_ROOT}/$file" || continue
    [[ "$(head -c3 "${REPO_ROOT}/$file")" == $'\xef\xbb\xbf' ]] || return 1
  done < <(git -C "$REPO_ROOT" ls-files '*.ps1' '*.psm1' '*.psd1')
}
check "scripts PowerShell non ASCII avec BOM" ps1_have_bom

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

# --- 6) installation puis désinstallation (HOME factice) --------------------
log_info "[6/6] installation puis désinstallation..."

# Simule le système et le réseau : rien ne sort du bac à sable.
make_sandbox() {
  sandbox="$(mktemp -d -t lucky-smoke-uninstall-XXXXXX)"
  fake_home="$sandbox/home"
  stubs="$sandbox/bin"
  mkdir -p "$stubs" "$fake_home" "$sandbox/dconf" "$sandbox/net"
  printf '/bin/bash\n' >"$sandbox/shell"

  local cmd
  for cmd in zsh fish sudo apt-get brew fc-cache wget konsole alacritty kitty wezterm xfce4-terminal; do
    printf '#!/bin/sh\nexit 0\n' >"$stubs/$cmd"
  done
  # pipx : mémorise si powerline-status est installé.
  cat >"$stubs/pipx" <<EOF
#!/bin/sh
case "\$1" in
  list) cat "$sandbox/pipx" 2>/dev/null || true ;;
  install) echo powerline-status >"$sandbox/pipx" ;;
  uninstall) rm -f "$sandbox/pipx" ;;
esac
EOF
  # shellcheck disable=SC2016  # $2 et $(cat) sont évalués par le script simulé
  printf '#!/bin/sh\nprintf "%%s\\n" "$2" >"%s"\n' "$sandbox/shell" >"$stubs/chsh"
  # shellcheck disable=SC2016
  printf '#!/bin/sh\necho "u:x:1:1::/h:$(cat "%s")"\n' "$sandbox/shell" >"$stubs/getent"
  cat >"$stubs/git" <<'EOF'
#!/bin/sh
[ "$1" = clone ] || exit 1
for last; do :; done
mkdir -p "$last"
EOF
  cat >"$stubs/dconf" <<EOF
#!/bin/sh
db="$sandbox/dconf"
key() { printf '%s' "\$1" | tr '/:' '__'; }
case "\$1" in
  read) cat "\$db/\$(key "\$2")" 2>/dev/null || true ;;
  write) printf '%s\n' "\$3" >"\$db/\$(key "\$2")" ;;
  load) cat >"\$db/\$(key "\$2")" ;;
  reset) if [ "\$2" = -f ]; then rm -f "\$db/\$(key "\$3")"*; else rm -f "\$db/\$(key "\$2")"; fi ;;
esac
EOF

  # Faux installeur Oh My Zsh (même traitement de ~/.zshrc que le vrai).
  cat >"$sandbox/net/install.sh" <<'EOF'
omz="$HOME/.oh-my-zsh"
mkdir -p "$omz/custom/plugins" "$omz/templates"
printf 'export ZSH=x\nZSH_THEME="robbyrussell"\n' >"$omz/templates/zshrc.zsh-template"
if [ ! -f "$HOME/.zshrc" ] || [ "${KEEP_ZSHRC:-no}" != yes ]; then
  [ -f "$HOME/.zshrc" ] && mv "$HOME/.zshrc" "$HOME/.zshrc.pre-oh-my-zsh"
  cp "$omz/templates/zshrc.zsh-template" "$HOME/.zshrc"
fi
EOF
  printf 'faux oh-my-posh\n' >"$sandbox/net/posh"
  local sum asset
  sum="$(lucky_sha256 "$sandbox/net/posh")"
  for asset in linux-amd64 linux-arm64 darwin-amd64 darwin-arm64; do
    printf '%s  posh-%s\n' "$sum" "$asset"
  done >"$sandbox/net/checksums.txt"
  cat >"$stubs/curl" <<EOF
#!/bin/sh
out=""
while [ \$# -gt 1 ]; do
  [ "\$1" = --output ] && out="\$2"
  shift
done
case "\$1" in
  */install.sh) cp "$sandbox/net/install.sh" "\$out" ;;
  */checksums.txt) cp "$sandbox/net/checksums.txt" "\$out" ;;
  */posh-*) cp "$sandbox/net/posh" "\$out" ;;
esac
EOF
  chmod +x "$stubs"/*
}

# shellcheck disable=SC2329  # appelée indirectement par run_test
in_sandbox() {
  # in_sandbox <script du dépôt> [args...]
  local script="$1"
  shift
  env HOME="$fake_home" PATH="$stubs:/usr/bin:/bin" SHELL=/bin/bash \
    MVNUEL_VIM_POWERLINE=1 MVNUEL_ENABLE_BASH=1 MVNUEL_ENABLE_FISH=1 \
    /bin/bash "${REPO_ROOT}/${script}" "$@" </dev/null
}

snapshot() {
  # Contenu du HOME et de dconf, sauvegardes d'installation exclues.
  local f
  (cd "$sandbox" && find home dconf -type f ! -name '*.bak.mvnuel-*' | LC_ALL=C sort \
    | while IFS= read -r f; do printf '%s %s\n' "$f" "$(cksum <"$f")"; done)
}

# shellcheck disable=SC2329  # appelée indirectement par check
same_as() { [[ "$1" == "$(snapshot)" ]]; }

if [[ "$TARGET_OS" != "$(lucky_os)" ]] || [[ "$TARGET_OS" == "unknown" ]]; then
  log_warn "SKIP  désinstallation factice (OS ciblé différent de l'hôte)"
else
  # a) HOME vierge : tout ce qui a été ajouté disparaît.
  make_sandbox
  before="$(snapshot)"
  run_test "vierge : install" in_sandbox "${TARGET_OS}/install.sh" --yes
  run_test "vierge : uninstall --yes" in_sandbox "${TARGET_OS}/uninstall.sh" --yes
  check "vierge : aucun fichier restant" same_as "$before"
  check "vierge : Oh My Zsh retiré" test ! -e "$fake_home/.oh-my-zsh"
  rm -rf "$sandbox"

  # b) Réglages personnels : ils reviennent à l'identique.
  make_sandbox
  mkdir -p "$fake_home/.config/kitty" "$fake_home/.config/alacritty" "$fake_home/.config/wezterm" \
    "$fake_home/.config/fish" "$fake_home/.config/xfce4/terminal" "$fake_home/.local/share/konsole"
  for f in .zshrc .vimrc .bashrc .dircolors .config/kitty/kitty.conf .config/alacritty/alacritty.toml \
    .config/wezterm/wezterm.lua .config/fish/config.fish .config/xfce4/terminal/terminalrc \
    .local/share/konsole/Mvnuel.colorscheme .zshrc.local; do
    # « mvnuel » dans un chemin perso ne doit pas faire passer le fichier pour le nôtre.
    printf '# perso %s /home/mvnuel\n' "$f" >"$fake_home/$f"
  done
  if [[ "$TARGET_OS" == "linux" ]]; then
    printf "['aaaa']\n" >"$sandbox/dconf/_org_gnome_terminal_legacy_profiles__list"
    printf "'aaaa'\n" >"$sandbox/dconf/_org_gnome_terminal_legacy_profiles__default"
  fi
  before="$(snapshot)"
  run_test "perso : install" in_sandbox "${TARGET_OS}/install.sh" --yes
  run_test "perso : réinstallation" in_sandbox "${TARGET_OS}/install.sh" --yes
  installed="$(snapshot)"
  run_test "perso : uninstall --dry-run" in_sandbox "${TARGET_OS}/uninstall.sh" --yes --dry-run
  check "perso : --dry-run ne modifie rien" same_as "$installed"
  run_test "perso : uninstall --yes" in_sandbox "${TARGET_OS}/uninstall.sh" --yes
  check "perso : état d'origine retrouvé" same_as "$before"
  check "perso : shell de connexion rétabli" grep -qx '/bin/bash' "$sandbox/shell"
  run_test "perso : second uninstall" in_sandbox "${TARGET_OS}/uninstall.sh" --yes
  check "perso : second passage sans effet" same_as "$before"
  rm -rf "$sandbox"

  # e) Mise à jour : ajouts au .zshrc et thème choisi sont conservés.
  make_sandbox
  run_test "maj : install" in_sandbox "${TARGET_OS}/install.sh" --yes
  printf 'export AJOUT_PERSO=1\n' >>"$fake_home/.zshrc"
  # zsh déjà par défaut : chsh (qui demande le mot de passe) n'est pas relancé.
  printf '/opt/perso/zsh\n' >"$sandbox/shell"
  printf 'ocean\n' >"$fake_home/.config/mvnuel/theme"
  run_test "maj : install_profile" in_sandbox "${TARGET_OS}/install_profile.sh" --yes
  check "maj : .zshrc modifié conservé" grep -q 'AJOUT_PERSO' "$fake_home/.zshrc"
  check "maj : nouvelle version proposée à côté" cmp "${REPO_ROOT}/${TARGET_OS}/configs/.zshrc" "$fake_home/.zshrc.lucky-new"
  if [[ "$TARGET_OS" == "linux" ]]; then
    check "maj : chsh non relancé" grep -qx '/opt/perso/zsh' "$sandbox/shell"
  fi
  check "maj : thème actif conservé" cmp "${REPO_ROOT}/themes/ocean/ocean.omp.json" "$fake_home/.config/mvnuel/mvnuel.omp.json"
  # Version précédente non modifiée (empreinte notée au journal) : remplacée.
  printf '# Prompt Mvnuel via oh-my-posh (ancienne version)\n' >"$fake_home/.zshrc"
  printf 'zshrc_sha=%s\n' "$(lucky_sha256 "$fake_home/.zshrc")" >"$fake_home/.config/mvnuel/install-state"
  run_test "maj : install_profile (non modifié)" in_sandbox "${TARGET_OS}/install_profile.sh" --yes
  check "maj : .zshrc non modifié remplacé" cmp "${REPO_ROOT}/${TARGET_OS}/configs/.zshrc" "$fake_home/.zshrc"
  check "maj : proposition retirée" test ! -e "$fake_home/.zshrc.lucky-new"
  rm -rf "$sandbox"

  # c) Outils présents avant Lucky Terminal : jamais retirés par --yes.
  make_sandbox
  mkdir -p "$fake_home/.oh-my-zsh/custom/plugins/zsh-autosuggestions" "$fake_home/.local/bin"
  printf 'mon omz\n' >"$fake_home/.oh-my-zsh/custom/plugins/zsh-autosuggestions/perso"
  cp "$sandbox/net/posh" "$fake_home/.local/bin/oh-my-posh"
  echo powerline-status >"$sandbox/pipx"
  run_test "préexistant : install" in_sandbox "${TARGET_OS}/install.sh" --yes
  run_test "préexistant : uninstall --yes" in_sandbox "${TARGET_OS}/uninstall.sh" --yes
  check "préexistant : oh-my-posh conservé" test -f "$fake_home/.local/bin/oh-my-posh"
  check "préexistant : Oh My Zsh conservé" test -f "$fake_home/.oh-my-zsh/custom/plugins/zsh-autosuggestions/perso"
  check "préexistant : plug-in ajouté retiré" test ! -e "$fake_home/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting"
  check "préexistant : powerline-status conservé" test -f "$sandbox/pipx"
  rm -rf "$sandbox"

  # d) Installation d'une version antérieure (sans journal) : le vrai ~/.zshrc
  #    est celui renommé par Oh My Zsh, pas le modèle sauvegardé ensuite.
  make_sandbox
  HOME="$fake_home" sh "$sandbox/net/install.sh"
  printf '# perso\n' >"$fake_home/.zshrc.pre-oh-my-zsh"
  cp "$fake_home/.zshrc" "$fake_home/.zshrc.bak.mvnuel-20250101-000000"
  cp "${REPO_ROOT}/${TARGET_OS}/configs/.zshrc" "$fake_home/.zshrc"
  run_test "sans journal : uninstall --yes" in_sandbox "${TARGET_OS}/uninstall.sh" --yes
  check "sans journal : ~/.zshrc d'origine restauré" grep -qx '# perso' "$fake_home/.zshrc"
  check "sans journal : Oh My Zsh conservé" test -d "$fake_home/.oh-my-zsh"
  rm -rf "$sandbox"
fi

# --- paquet .deb : la commande installée doit fonctionner ---------------------
if [[ "$TARGET_OS" == "linux" && "$(lucky_os)" == "linux" ]] && command -v dpkg-deb >/dev/null 2>&1; then
  log_info "[+] paquet .deb..."
  pkg="$(mktemp -d -t lucky-smoke-deb-XXXXXX)"
  run_test "build-deb" bash "${REPO_ROOT}/packaging/linux/build-deb.sh" --version 9.9.9 --out-dir "$pkg"
  run_test "extraction du .deb" dpkg-deb -x "$pkg/lucky-terminal_9.9.9_all.deb" "$pkg/root"
  # Le lien du paquet est relatif : il se résout aussi hors de /.
  installed_cmd="$pkg/root/usr/bin/lucky-terminal"
  check "paquet : version par le lien symbolique" test "$("$installed_cmd" version 2>/dev/null)" = "9.9.9"
  run_test "paquet : theme list" env HOME="$pkg/home" "$installed_cmd" theme list
  run_test "paquet : uninstall --dry-run" env HOME="$pkg/home" "$installed_cmd" uninstall --dry-run --yes
  rm -rf "$pkg"
fi

# --- installateur .msi (si wixl est installé) --------------------------------
if [[ "$TARGET_OS" == "linux" && "$(lucky_os)" == "linux" ]] && command -v wixl >/dev/null 2>&1 && command -v msibuild >/dev/null 2>&1; then
  log_info "[+] installateur .msi..."
  pkg="$(mktemp -d -t lucky-smoke-msi-XXXXXX)"
  run_test "build-msi" bash "${REPO_ROOT}/packaging/windows/build-msi.sh" --version 9.9.9 --out-dir "$pkg"
  check "msi généré" test -s "$pkg/lucky-terminal_9.9.9.msi"
  check "msi : PATH retiré à la désinstallation" bash -c "msiinfo export '$pkg/lucky-terminal_9.9.9.msi' Environment | grep -q '=-PATH'"
  rm -rf "$pkg"
fi

echo ""
if [[ "$failures" -eq 0 ]]; then
  log_ok "Smoke Bash : $total tests, 0 échec."
  exit "$LUCKY_EXIT_OK"
else
  log_error "Smoke Bash : $failures échec(s) sur $total tests."
  exit "$LUCKY_EXIT_GENERIC"
fi
