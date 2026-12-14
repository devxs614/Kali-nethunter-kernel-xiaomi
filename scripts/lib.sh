#!/usr/bin/env bash
# Funciones comunes para todos los scripts del build NetHunter mojito/sunny.
# Uso: source "$(dirname "$0")/lib.sh"
set -euo pipefail

log()  { printf '\033[1;34m[*]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[+]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*" >&2; }
die()  {
  printf '\033[1;31m[x]\033[0m %s\n' "$*" >&2
  # En GitHub Actions, además como anotación (visible en la API de check-runs).
  [ "${GITHUB_ACTIONS:-}" = true ] && printf '::error title=%s::%s\n' "$(basename "$0")" "$*" || true
  exit 1
}
# gh_annotate <nivel> <fichero-con-líneas>: vuelca líneas como anotaciones de Actions.
gh_annotate() {
  [ "${GITHUB_ACTIONS:-}" = true ] || return 0
  local lvl="$1" f="$2"
  [ -f "$f" ] || return 0
  head -c 3500 "$f" | sed 's/%/%25/g' | awk -v l="$lvl" -v t="$(basename "$0")" 'BEGIN{ORS=""} {gsub(/\r/,""); a=a $0 "%0A"} END{print "::" l " title=" t "::" a "\n"}'
}
require() { command -v "$1" >/dev/null 2>&1 || die "Falta la herramienta: $1"; }

# Descarga verificable: download <url> <destino> [sha256]
download() {
  local url="$1" out="$2" sum="${3:-}"
  log "Descargando $url"
  curl -fL --retry 3 --retry-delay 5 -o "$out" "$url" || die "Fallo al descargar $url"
  if [ -n "$sum" ]; then
    echo "$sum  $out" | sha256sum -c - || die "SHA256 no coincide: $out"
  fi
}

# Clona <url> en <dir> fijado a <commit> (si se da) o a la punta de <branch>.
# Es idempotente: si <dir> ya existe en el commit pedido, no hace nada.
# Uso: git_fetch_pinned <url> <dir> <branch> [commit]
git_fetch_pinned() {
  local url="$1" dir="$2" branch="$3" commit="${4:-}"
  if [ -d "$dir/.git" ]; then
    # Tras 20_apply_nethunter.sh, HEAD lleva commits locales: se compara con el tag nh-base.
    local base
    base="$(git -C "$dir" rev-parse -q --verify 'refs/tags/nh-base^{commit}' 2>/dev/null || git -C "$dir" rev-parse HEAD)"
    if [ -n "$commit" ] && [ "$base" != "$commit" ]; then
      warn "$dir existe pero no está en $commit; lo vuelvo a clonar"
      rm -rf "$dir"
    else
      log "$dir ya existe ($(git -C "$dir" rev-parse --short HEAD)); no se vuelve a clonar"
      return 0
    fi
  fi
  if [ -n "$commit" ]; then
    log "Clonando $url @ $commit"
    git init -q "$dir"
    git -C "$dir" remote add origin "$url"
    git -C "$dir" fetch -q --depth=1 origin "$commit" || return 1
    git -C "$dir" -c advice.detachedHead=false checkout -q FETCH_HEAD
  else
    log "Clonando $url (rama $branch, punta)"
    git clone -q --depth=1 -b "$branch" "$url" "$dir" || return 1
  fi
}

# Raíz del repo orquestador y configuración común.
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../config/build.env
source "$REPO_ROOT/config/build.env"
: "${WORK:=$REPO_ROOT/work}"
: "${TC_DIR:=$WORK/toolchains}"
K="$WORK/kernel"
export REPO_ROOT WORK TC_DIR K

# Identidad de git para los commits locales dentro del árbol del kernel.
export GIT_AUTHOR_NAME="${GIT_AUTHOR_NAME:-NetHunter mojito CI}"
export GIT_AUTHOR_EMAIL="${GIT_AUTHOR_EMAIL:-nethunter-mojito@users.noreply.github.com}"
export GIT_COMMITTER_NAME="$GIT_AUTHOR_NAME"
export GIT_COMMITTER_EMAIL="$GIT_AUTHOR_EMAIL"

# make del kernel con el toolchain LLVM completo (como el device tree: LLVM=1 LLVM_IAS=1).
export PATH="$TC_DIR/clang/bin:$PATH"
: "${JOBS:=$(nproc)}"
kmake() {
  make -C "$K" -j"$JOBS" O=out ARCH=arm64 SUBARCH=arm64 LLVM=1 LLVM_IAS=1 \
    KBUILD_BUILD_USER="$KBUILD_BUILD_USER" KBUILD_BUILD_HOST="$KBUILD_BUILD_HOST" \
    ${KBUILD_BUILD_TIMESTAMP:+KBUILD_BUILD_TIMESTAMP="$KBUILD_BUILD_TIMESTAMP"} \
    ${CC_WRAPPER:+CC="$CC_WRAPPER clang"} "$@"
}

# Lista de símbolos núcleo (sin comentarios ni líneas vacías).
core_symbols() { grep -v -E '^\s*(#|$)' "$REPO_ROOT/config/nethunter_core.list"; }
