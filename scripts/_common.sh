#!/usr/bin/env bash
# scripts/_common.sh — Helpers partagés pour les scripts Bash Lucky Terminal.
#
# À dot-sourcer depuis un script :
#   SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
#   . "${SCRIPT_DIR}/../scripts/_common.sh"
#
# Compatible Bash 3.2 (macOS) : pas de ${var,,}, pas d'associative arrays,
# pas de `mapfile`/`readarray`.
#
# Pendant Bash de windows/_common.ps1 pour PowerShell.

# --- Garde d'inclusion : évite les ré-exécutions multiples. ---
if [[ "${LUCKY_COMMON_LOADED:-0}" -eq 1 ]]; then
  return 0 2>/dev/null || true
fi
LUCKY_COMMON_LOADED=1
LUCKY_SCRIPTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# --- Codes de sortie (convention projet) ---------------------------------
# Utilisés par `die`, par les scripts appelant, et par la CI pour diagnostic.
# 0-9  : cas normaux
# 10+  : interactions utilisateur (refus, annulation)
# 20+  : pré-conditions système (OS, permissions)
readonly LUCKY_EXIT_OK=0
readonly LUCKY_EXIT_GENERIC=1         # erreur générique non classée
readonly LUCKY_EXIT_MISSING_TOOL=2    # commande/dépendance absente
readonly LUCKY_EXIT_USAGE=3           # mauvais usage CLI
readonly LUCKY_EXIT_CANCELLED=10      # refus utilisateur (confirm répondu non)
readonly LUCKY_EXIT_UNSUPPORTED_OS=20 # OS / plateforme non prise en charge
readonly LUCKY_EXIT_MISSING_FILE=21   # fichier attendu absent du dépôt

# --- Couleurs (activées si stderr est un TTY et NO_COLOR non défini) ----
if [[ -t 2 ]] && [[ -z "${NO_COLOR:-}" ]]; then
  _LK_COL_RESET=$'\033[0m'
  _LK_COL_INFO=$'\033[36m'  # cyan
  _LK_COL_OK=$'\033[32m'    # green
  _LK_COL_WARN=$'\033[33m'  # yellow
  _LK_COL_ERROR=$'\033[31m' # red
else
  _LK_COL_RESET=''
  _LK_COL_INFO=''
  _LK_COL_OK=''
  _LK_COL_WARN=''
  _LK_COL_ERROR=''
fi

# --- Logs standardisés ---------------------------------------------------
log_info() { printf '%s[INFO]%s  %s\n' "$_LK_COL_INFO" "$_LK_COL_RESET" "$*"; }
log_ok() { printf '%s[OK]%s    %s\n' "$_LK_COL_OK" "$_LK_COL_RESET" "$*"; }
log_warn() { printf '%s[WARN]%s  %s\n' "$_LK_COL_WARN" "$_LK_COL_RESET" "$*" >&2; }
log_error() { printf '%s[ERROR]%s %s\n' "$_LK_COL_ERROR" "$_LK_COL_RESET" "$*" >&2; }

# --- Erreur fatale -------------------------------------------------------
# Usage : die "Message"              # exit LUCKY_EXIT_GENERIC
#         die "Message" 2            # exit avec code personnalisé
die() {
  local rc="${2:-$LUCKY_EXIT_GENERIC}"
  log_error "$1"
  exit "$rc"
}

# --- Vérification d'outils ----------------------------------------------
# Usage : require_cmd git
#         require_cmd dconf "apt install dconf-cli"
require_cmd() {
  local cmd="$1"
  local hint="${2:-}"
  if ! command -v "$cmd" >/dev/null 2>&1; then
    if [[ -n "$hint" ]]; then
      die "Commande requise introuvable : '$cmd'. Installation : $hint" "$LUCKY_EXIT_MISSING_TOOL"
    else
      die "Commande requise introuvable : '$cmd'" "$LUCKY_EXIT_MISSING_TOOL"
    fi
  fi
}

# --- Conversion minuscule (compat Bash 3.2) -----------------------------
_sh_tolower() {
  printf '%s' "$1" | tr '[:upper:]' '[:lower:]'
}

# --- Détection OS ---------------------------------------------------------
# Retourne : "linux", "macos", ou "unknown".
lucky_os() {
  case "$(uname -s)" in
    Darwin) echo "macos" ;;
    Linux) echo "linux" ;;
    *) echo "unknown" ;;
  esac
}

# lucky_arch : architecture CPU normalisée (amd64, arm64) ou "unknown".
lucky_arch() {
  case "$(uname -m)" in
    x86_64 | amd64) echo "amd64" ;;
    aarch64 | arm64) echo "arm64" ;;
    *) echo "unknown" ;;
  esac
}

# --- Distribution Linux & gestionnaire de paquets -------------------------
# lucky_distro : ID de la distribution (ex. ubuntu, debian, fedora, arch,
#                opensuse-tumbleweed) ou "unknown".
lucky_distro() {
  if [[ -f /etc/os-release ]]; then
    sed -nE 's/^ID=//p' /etc/os-release | head -1 | tr -d '"' | tr '[:upper:]' '[:lower:]'
  else
    echo "unknown"
  fi
}

# lucky_pkg_manager : gestionnaire de paquets disponible (apt/dnf/pacman/zypper)
#                     ou "unknown". Détection par présence de la commande.
lucky_pkg_manager() {
  if command -v apt-get >/dev/null 2>&1; then
    echo "apt"
  elif command -v dnf >/dev/null 2>&1; then
    echo "dnf"
  elif command -v pacman >/dev/null 2>&1; then
    echo "pacman"
  elif command -v zypper >/dev/null 2>&1; then
    echo "zypper"
  else
    echo "unknown"
  fi
}

# lucky_pkg_install <paquets...>
# Installe des paquets via le gestionnaire détecté (respecte --dry-run).
# apt rafraîchit d'abord ses index ; les autres gestionnaires le font déjà.
lucky_pkg_install() {
  local manager
  manager="$(lucky_pkg_manager)"
  case "$manager" in
    apt)
      lucky_run sudo apt update
      lucky_run sudo apt install -y "$@"
      ;;
    dnf)
      lucky_run sudo dnf install -y "$@"
      ;;
    pacman)
      lucky_run sudo pacman -Sy --noconfirm "$@"
      ;;
    zypper)
      lucky_run sudo zypper --non-interactive install "$@"
      ;;
    *)
      die "Gestionnaire de paquets non supporté (détecté : '$manager'). Attendu : apt, dnf, pacman ou zypper." "$LUCKY_EXIT_UNSUPPORTED_OS"
      ;;
  esac
}

# --- Journal d'installation ----------------------------------------------
# ~/.config/mvnuel/install-state (lignes « clé=valeur ») note ce que Lucky
# Terminal a réellement ajouté. La désinstallation ne retire sans question que
# ce qui y figure : ce que l'utilisateur avait déjà n'y est jamais inscrit.
lucky_state_file() { printf '%s' "$HOME/.config/mvnuel/install-state"; }

lucky_state_has() { grep -q "^$1=" "$(lucky_state_file)" 2>/dev/null; }

lucky_state_get() { sed -n "s|^$1=||p" "$(lucky_state_file)" 2>/dev/null | head -1 || true; }

lucky_state_del() {
  local file tmp
  file="$(lucky_state_file)"
  [[ "${LUCKY_DRY_RUN:-0}" -ne 1 && -f "$file" ]] || return 0
  tmp="$(grep -v "^$1=" "$file" || true)"
  if [[ -n "$tmp" ]]; then
    printf '%s\n' "$tmp" >"$file"
  else
    rm -f "$file"
  fi
}

lucky_state_set() {
  local file
  file="$(lucky_state_file)"
  [[ "${LUCKY_DRY_RUN:-0}" -ne 1 ]] || return 0
  lucky_state_del "$1"
  mkdir -p "$(dirname "$file")"
  printf '%s=%s\n' "$1" "${2:-1}" >>"$file"
}

# Vrai si une installation de Lucky Terminal est déjà en place.
lucky_was_installed() {
  [[ -f "$HOME/.config/mvnuel/version" || -f "$HOME/.config/mvnuel/mvnuel.omp.json" ]]
}

# lucky_install_ohmyposh
# Installe le binaire oh-my-posh (moteur de prompt unifié) dans ~/.local/bin,
# depuis les releases GitHub, avec vérification SHA256 contre checksums.txt.
# Variables d'environnement :
#   OHMYPOSH_VERSION   Version/tag à installer (défaut : v33.6.1, épinglée).
#   OHMYPOSH_SHA256    SHA256 attendu du binaire (défaut : lu dans checksums.txt).
lucky_install_ohmyposh() {
  local version="${OHMYPOSH_VERSION:-v33.6.1}"
  local arch os_name asset base_url
  arch="$(lucky_arch)"
  os_name="$(lucky_os)"
  [[ "$arch" != "unknown" ]] || die "Architecture CPU non supportée pour oh-my-posh : $(uname -m)." "$LUCKY_EXIT_UNSUPPORTED_OS"
  case "$os_name" in
    linux) asset="posh-linux-$arch" ;;
    macos) asset="posh-darwin-$arch" ;;
    *) die "oh-my-posh non géré sur '$os_name'." "$LUCKY_EXIT_UNSUPPORTED_OS" ;;
  esac

  base_url="https://github.com/JanDeDobbeleer/oh-my-posh/releases/download/${version}"
  if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
    log_info "[dry-run] téléchargement de $asset ($base_url) + vérification SHA256"
    log_info "[dry-run] installation vers $HOME/.local/bin/oh-my-posh"
    return 0
  fi

  local tmp_dir expected
  tmp_dir="$(mktemp -d -t lucky-omp-XXXXXX)"
  # shellcheck disable=SC2064
  trap "rm -rf '$tmp_dir'" RETURN

  lucky_download "$base_url/$asset" "$tmp_dir/$asset"
  lucky_download "$base_url/checksums.txt" "$tmp_dir/checksums.txt"

  expected="${OHMYPOSH_SHA256:-}"
  if [[ -z "$expected" ]]; then
    expected="$(awk -v asset="$asset" '$2 == asset { print $1; exit }' "$tmp_dir/checksums.txt")"
    [[ -n "$expected" ]] || die "Somme SHA256 introuvable pour $asset dans checksums.txt." "$LUCKY_EXIT_GENERIC"
  fi
  lucky_verify_sha256 "$tmp_dir/$asset" "$expected"

  local existed=0
  [[ -e "$HOME/.local/bin/oh-my-posh" ]] && existed=1
  lucky_run mkdir -p "$HOME/.local/bin"
  lucky_run cp "$tmp_dir/$asset" "$HOME/.local/bin/oh-my-posh"
  lucky_run chmod +x "$HOME/.local/bin/oh-my-posh"
  # Un binaire déjà présent avant Lucky Terminal n'est jamais inscrit.
  if [[ "$existed" -eq 0 ]] || lucky_state_has omp_sha; then
    lucky_state_set omp_sha "$(lucky_sha256 "$HOME/.local/bin/oh-my-posh")"
  fi
  log_ok "oh-my-posh installé : $HOME/.local/bin/oh-my-posh ($version)"
}

# --- Confirmations interactives -----------------------------------------
# Bypass non-interactif : LUCKY_AUTO_YES=1 (mis par --yes via parse_common_args).
# Retour : 0 = oui, 1 = non.
confirm() {
  local msg="$1"
  if [[ "${LUCKY_AUTO_YES:-0}" -eq 1 ]]; then
    log_info "OK (mode --yes) : $msg"
    return 0
  fi
  local reply=""
  read -r -p "$msg [o/N] " reply
  local lc
  lc="$(_sh_tolower "$reply")"
  [[ "$lc" == "o" || "$lc" == "oui" || "$lc" == "y" || "$lc" == "yes" ]]
}

# --- Parsing des options communes ---------------------------------------
# Reconnaît : -y/--yes, -v/--verbose, --dry-run, -h/--help (à gérer par le script).
# Les arguments non consommés sont stockés dans LUCKY_REMAINING_ARGS (array).
#
# Usage :
#   parse_common_args "$@"
#   set -- ${LUCKY_REMAINING_ARGS[@]+"${LUCKY_REMAINING_ARGS[@]}"}  # restaure $@ avec les args restants
LUCKY_AUTO_YES=0
LUCKY_VERBOSE=0
LUCKY_DRY_RUN=0
LUCKY_REMAINING_ARGS=()

parse_common_args() {
  LUCKY_REMAINING_ARGS=()
  while [[ $# -gt 0 ]]; do
    case "$1" in
      -y | --yes) LUCKY_AUTO_YES=1 ;;
      -v | --verbose) LUCKY_VERBOSE=1 ;;
      --dry-run) LUCKY_DRY_RUN=1 ;;
      *) LUCKY_REMAINING_ARGS+=("$1") ;;
    esac
    shift
  done
}

# --- Wrapper dry-run -----------------------------------------------------
# Usage : lucky_run rm -rf "$HOME/.foo"
# En mode --dry-run, affiche la commande au lieu de l'exécuter.
lucky_run() {
  if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
    log_info "[dry-run] $*"
    return 0
  fi
  "$@"
}

# --- Copie avec sauvegarde ----------------------------------------------
# lucky_backup_copy <src> <dest>
# Copie <src> vers <dest>. Un <dest> existant et différent est d'abord
# sauvegardé en <dest>.bak.mvnuel-<ts> ; un contenu identique n'en crée pas,
# pour que `rollback` retrouve la version de l'utilisateur après réinstallation.
lucky_backup_copy() {
  local src="$1" dest="$2"
  if [[ -f "$dest" ]] && ! cmp -s "$src" "$dest"; then
    local bak
    bak="${dest}.bak.mvnuel-$(date +%Y%m%d-%H%M%S)"
    lucky_run cp "$dest" "$bak"
    log_info "    fichier existant sauvegardé : $bak"
  fi
  lucky_run mkdir -p "$(dirname "$dest")"
  lucky_run cp "$src" "$dest"
}

# Signature d'un ~/.zshrc venant de Lucky Terminal (toutes versions).
LUCKY_MARK_ZSHRC='Prompt Mvnuel via oh-my-posh|ZSH_THEME="mvnuel-agnoster"|^# Mvnuel — macOS'

# Confirmation que --yes n'accorde pas : pour ce dont l'origine est inconnue.
lucky_confirm_explicit() {
  [[ "${LUCKY_AUTO_YES:-0}" -ne 1 && "${LUCKY_DRY_RUN:-0}" -ne 1 && -t 0 ]] || return 1
  confirm "$1"
}

# lucky_install_zshrc <source>
# Installe ~/.zshrc sans jamais désactiver des réglages ajoutés par l'utilisateur
# à notre version : dans ce cas le fichier est gardé (sauf accord explicite) et
# la nouvelle version est posée à côté, en ~/.zshrc.lucky-new.
lucky_install_zshrc() {
  local src="$1" dest="$HOME/.zshrc" sum
  if [[ -f "$dest" ]] && ! cmp -s "$src" "$dest"; then
    if grep -qE -- "$LUCKY_MARK_ZSHRC" "$dest"; then
      sum="$(lucky_sha256 "$dest")"
      if [[ "$sum" != "$(lucky_state_get zshrc_sha)" ]] \
        && ! grep -qx "$sum" "${LUCKY_SCRIPTS_DIR}/zshrc-shipped.sha256"; then
        log_warn "Vous avez modifié ~/.zshrc depuis son installation."
        log_warn "Placez vos ajouts dans ~/.zshrc.local : il n'est jamais remplacé."
        if ! lucky_confirm_explicit "Remplacer ~/.zshrc (une sauvegarde sera gardée) ?"; then
          log_warn "Fichier ~/.zshrc conservé. Nouvelle version : ~/.zshrc.lucky-new"
          lucky_run cp "$src" "$dest.lucky-new"
          return 0
        fi
      fi
    else
      log_warn "Votre ~/.zshrc va être remplacé (sauvegarde gardée)."
      log_warn "Reprenez vos ajouts dans ~/.zshrc.local : il n'est jamais remplacé."
    fi
  fi
  lucky_backup_copy "$src" "$dest"
  lucky_run rm -f "$dest.lucky-new"
  if [[ "${LUCKY_DRY_RUN:-0}" -ne 1 ]]; then
    lucky_state_set zshrc_sha "$(lucky_sha256 "$dest")"
  fi
}

# Thème actif noté par l'installation ou « theme set » (défaut : automnale).
lucky_active_theme() {
  local theme=""
  if [[ -f "$HOME/.config/mvnuel/theme" ]]; then
    theme="$(tr -d '[:space:]' <"$HOME/.config/mvnuel/theme")"
  fi
  printf '%s' "${theme:-automnale}"
}

# lucky_ensure_ohmyposh
# Installe oh-my-posh s'il est absent (ex. mise à jour depuis une v1.x, qui ne
# relance que install_profile.sh).
lucky_ensure_ohmyposh() {
  if command -v oh-my-posh >/dev/null 2>&1 || [[ -x "$HOME/.local/bin/oh-my-posh" ]]; then
    return 0
  fi
  log_info "oh-my-posh absent : installation..."
  lucky_install_ohmyposh
}

# --- Téléchargements sécurisés ------------------------------------------
# Les helpers suivants imposent HTTPS + retries + option de vérif SHA256.
# Objectifs :
#   1. Éviter les 'curl | sh' sans filet : on télécharge dans un fichier
#      temporaire, on peut vérifier une checksum, puis on exécute.
#   2. Autoriser l'utilisateur avancé à épingler une source via variables
#      d'environnement (cf. les différents scripts install_*.sh).
#   3. Respecter --dry-run comme lucky_run.
#
# Variables influentes :
#   LUCKY_ALLOW_HTTP=1  (défaut 0) : autorise les URLs http:// (déconseillé).
#
# Note compat : on privilégie curl (présent partout). wget en fallback.

# lucky_require_https <url>
# Renvoie 0 si l'URL est HTTPS ou si LUCKY_ALLOW_HTTP=1, sinon die.
lucky_require_https() {
  local url="$1"
  case "$url" in
    https://*) return 0 ;;
    http://*)
      if [[ "${LUCKY_ALLOW_HTTP:-0}" -eq 1 ]]; then
        log_warn "URL non chiffrée acceptée (LUCKY_ALLOW_HTTP=1) : $url"
        return 0
      fi
      die "URL non HTTPS refusée : $url (override via LUCKY_ALLOW_HTTP=1)" "$LUCKY_EXIT_GENERIC"
      ;;
    *) die "URL invalide : $url" "$LUCKY_EXIT_USAGE" ;;
  esac
}

# lucky_sha256 <file>
# Affiche le SHA256 du fichier (détecte l'outil disponible). Erreur si aucun.
lucky_sha256() {
  local file="$1"
  [[ -f "$file" ]] || die "lucky_sha256 : fichier introuvable : $file" "$LUCKY_EXIT_MISSING_FILE"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$file" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$file" | awk '{print $1}'
  elif command -v openssl >/dev/null 2>&1; then
    openssl dgst -sha256 "$file" | awk '{print $NF}'
  else
    die "Aucun outil SHA256 disponible (sha256sum / shasum / openssl)." "$LUCKY_EXIT_MISSING_TOOL"
  fi
}

# lucky_verify_sha256 <file> <expected_sha256>
# Compare le SHA256 du fichier à la valeur attendue ; die si diff.
lucky_verify_sha256() {
  local file="$1"
  local expected="$2"
  [[ -n "$expected" ]] || die "lucky_verify_sha256 : SHA256 attendu vide." "$LUCKY_EXIT_USAGE"
  local got
  got="$(lucky_sha256 "$file")"
  if [[ "$(_sh_tolower "$got")" != "$(_sh_tolower "$expected")" ]]; then
    log_error "Checksum SHA256 invalide pour $file"
    log_error "  attendu : $expected"
    log_error "  obtenu  : $got"
    die "Vérification d'intégrité échouée." "$LUCKY_EXIT_GENERIC"
  fi
  log_ok "SHA256 OK ($file)"
}

# lucky_download <url> <dest>
# Télécharge une URL vers <dest>. Refuse HTTP par défaut. Respecte --dry-run.
# Utilise curl en priorité, wget en fallback.
lucky_download() {
  local url="$1"
  local dest="$2"
  [[ -n "$url" && -n "$dest" ]] || die "lucky_download : arguments manquants (url, dest)." "$LUCKY_EXIT_USAGE"
  lucky_require_https "$url"

  if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
    log_info "[dry-run] download '$url' -> '$dest'"
    return 0
  fi

  if command -v curl >/dev/null 2>&1; then
    curl --proto '=https' --tlsv1.2 \
      --fail --silent --show-error --location \
      --retry 3 --retry-delay 2 \
      --output "$dest" \
      "$url"
  elif command -v wget >/dev/null 2>&1; then
    wget --https-only --tries=3 --waitretry=2 -q -O "$dest" "$url"
  else
    die "Aucun client HTTP disponible (curl / wget)." "$LUCKY_EXIT_MISSING_TOOL"
  fi
}

# lucky_resolve_version <root>
# Détermine la version depuis <root>/VERSION, <root>/version ou `git describe`.
lucky_resolve_version() {
  local root="${1:-.}"
  if [[ -f "$root/VERSION" ]]; then
    tr -d '[:space:]' <"$root/VERSION"
  elif [[ -f "$root/version" ]]; then
    tr -d '[:space:]' <"$root/version"
  elif command -v git >/dev/null 2>&1 && git -C "$root" rev-parse >/dev/null 2>&1; then
    local v
    v="$(git -C "$root" describe --tags --abbrev=0 2>/dev/null || true)"
    echo "${v#v}"
  else
    echo "unknown"
  fi
}

# lucky_write_version_marker <version>
# Enregistre la version installée dans ~/.config/mvnuel/version.
# Ce marqueur est relu par la notification de mise à jour au démarrage du shell.
lucky_write_version_marker() {
  local version="${1:-}"
  [[ -n "$version" && "$version" != "unknown" ]] || return 0
  local marker_dir="$HOME/.config/mvnuel"
  if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
    log_info "[dry-run] marqueur de version : $version -> $marker_dir/version"
    return 0
  fi
  mkdir -p "$marker_dir"
  printf '%s\n' "$version" >"$marker_dir/version"
  log_info "Version installée enregistrée : $marker_dir/version"
}

# lucky_fetch_and_verify <url> <dest> [expected_sha256]
# Télécharge puis vérifie le SHA256 si fourni (sinon simple log du SHA256 obtenu).
# Pratique pour les scripts d'install distants (ex. Oh My Zsh installer).
lucky_fetch_and_verify() {
  local url="$1"
  local dest="$2"
  local expected="${3:-}"
  lucky_download "$url" "$dest"
  if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
    return 0
  fi
  if [[ -n "$expected" ]]; then
    lucky_verify_sha256 "$dest" "$expected"
  else
    local got
    got="$(lucky_sha256 "$dest")"
    log_info "SHA256 obtenu : $got (aucune vérification demandée)"
  fi
}
