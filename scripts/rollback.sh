#!/usr/bin/env bash
#
# scripts/rollback.sh — Restaure les sauvegardes .bak.mvnuel-* (Linux / macOS).
#
# Usage :
#   ./scripts/rollback.sh --list            # liste les sauvegardes trouvées
#   ./scripts/rollback.sh ~/.zshrc          # restaure la sauvegarde la plus récente de ~/.zshrc
#   ./scripts/rollback.sh --dry-run ~/.zshrc
#   ./lucky-terminal rollback [--list] [<fichier>]
#
# Les scripts d'installation sauvegardent les fichiers écrasés sous la forme
# `<fichier>.bak.mvnuel-<YYYYMMDD-HHMMSS>` à côté de l'original.
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
# shellcheck source=./_common.sh
. "${SCRIPT_DIR}/_common.sh"

parse_common_args "$@"
set -- ${LUCKY_REMAINING_ARGS[@]+"${LUCKY_REMAINING_ARGS[@]}"}

LIST_ONLY=0
for arg in "$@"; do
  case "$arg" in
    --list | -l) LIST_ONLY=1 ;;
    --help | -h)
      awk '/^#/{print; next} {exit}' "$0"
      exit 0
      ;;
  esac
done

list_backups() {
  local found=0
  local f
  while IFS= read -r f; do
    [[ -n "$f" ]] || continue
    found=1
    log_info "$f"
  done < <(find "$HOME" -maxdepth 3 -name '*.bak.mvnuel-*' 2>/dev/null | sort)
  if [[ "$found" -eq 0 ]]; then
    log_info "Aucune sauvegarde .bak.mvnuel-* trouvée dans $HOME."
  fi
}

rollback_file() {
  local target="$1"
  # Expansion du tilde en tête de chemin.
  if [[ "$target" == "~"* ]]; then
    target="$HOME${target#\~}"
  fi
  local dir base
  dir="$(dirname "$target")"
  base="$(basename "$target")"
  [[ -d "$dir" ]] || die "Dossier introuvable : $dir" "$LUCKY_EXIT_MISSING_FILE"

  local latest
  latest="$(find "$dir" -maxdepth 1 -name "${base}.bak.mvnuel-*" -print 2>/dev/null | sort | tail -1)"
  [[ -n "$latest" ]] || die "Aucune sauvegarde .bak.mvnuel-* pour $target." "$LUCKY_EXIT_MISSING_FILE"

  if [[ "${LUCKY_DRY_RUN:-0}" -eq 1 ]]; then
    log_info "[dry-run] cp $latest -> $target"
    return 0
  fi

  # Sécurité : on ne perd pas l'état courant.
  if [[ -f "$target" ]]; then
    cp "$target" "$target.before-rollback-$(date +%Y%m%d-%H%M%S)"
  fi
  cp "$latest" "$target"
  log_ok "Restauration : $latest -> $target"
}

# --- Exécution -----------------------------------------------------------
if [[ "$LIST_ONLY" -eq 1 ]] || [[ $# -eq 0 ]]; then
  log_info "=== Sauvegardes .bak.mvnuel-* (les plus récentes en dernier) ==="
  list_backups
  exit "$LUCKY_EXIT_OK"
fi

for target in "$@"; do
  case "$target" in
    --list | -l) continue ;;
    *) rollback_file "$target" ;;
  esac
done

log_info "Terminé."
