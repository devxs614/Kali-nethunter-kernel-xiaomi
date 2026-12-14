#!/usr/bin/env bash
# Fase 0: dependencias de build (Ubuntu 22.04/24.04, runner de GitHub o local).
source "$(dirname "$0")/lib.sh"
export DEBIAN_FRONTEND=noninteractive
SUDO=""; [ "$(id -u)" -ne 0 ] && SUDO="sudo"

PKGS=(
  bc bison build-essential ca-certificates ccache cpio curl flex git
  libssl-dev libncurses-dev lz4 xz-utils zip unzip zstd rsync perl
  device-tree-compiler python3 kmod libelf-dev file
  binutils-aarch64-linux-gnu binutils-arm-linux-gnueabi
)
log "Instalando dependencias de build"
$SUDO apt-get update -qq
$SUDO apt-get install -y -qq --no-install-recommends "${PKGS[@]}"
ok "Entorno preparado"
