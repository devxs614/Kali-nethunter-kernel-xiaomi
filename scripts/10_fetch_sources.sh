#!/usr/bin/env bash
# Fase 1: obtiene las fuentes (kernel, kali-nethunter-kernel-builder, AnyKernel3)
# en commits fijados (canal stable) o en la punta de su rama (canal nightly).
source "$(dirname "$0")/lib.sh"
mkdir -p "$WORK"; cd "$WORK" || die "No puedo entrar en $WORK"

# 1) Kernel (ximi-mojito, rama $KSRC_BRANCH). Respaldo: espejo backslashxx.
if ! git_fetch_pinned "$KSRC_URL" kernel "$KSRC_BRANCH" "$KSRC_COMMIT"; then
  warn "Fallo el host principal; uso el espejo $KSRC_MIRROR"
  rm -rf kernel
  git_fetch_pinned "$KSRC_MIRROR" kernel "$KSRC_BRANCH" "$KSRC_COMMIT" || die "No pude clonar el kernel"
fi

# 2) Kali NetHunter kernel-builder (parches 4.14).
git_fetch_pinned "$KALI_BUILDER_URL" kali-nethunter-kernel-builder "$KALI_BUILDER_BRANCH" \
  "$( [ "$CHANNEL" = stable ] && echo "$KALI_BUILDER_COMMIT" )" || die "No pude clonar kernel-builder"

# 3) AnyKernel3.
git_fetch_pinned "$AK3_URL" AnyKernel3 "$AK3_BRANCH" \
  "$( [ "$CHANNEL" = stable ] && echo "$AK3_COMMIT" )" || die "No pude clonar AnyKernel3"

# Registro de procedencia.
{
  printf 'KERNEL  %s %s (rama %s, canal %s)\n' "$KSRC_URL" "$(git -C kernel rev-parse HEAD)" "$KSRC_BRANCH" "$CHANNEL"
  git -C kernel log -1 --format='        fecha %ci | %s'
  printf 'LINUX   %s\n' "$(make -s -C kernel kernelversion 2>/dev/null || echo '?')"
  printf 'BUILDER %s %s\n' "$KALI_BUILDER_URL" "$(git -C kali-nethunter-kernel-builder rev-parse HEAD)"
  printf 'AK3     %s %s\n' "$AK3_URL" "$(git -C AnyKernel3 rev-parse HEAD)"
} | tee "$WORK/sources.txt"
git -C kernel log -1 --format='KERNEL %H %ci %s' > "$WORK/kernel_commit.txt"

[ -f "kernel/arch/arm64/configs/$BASE_DEFCONFIG" ] || die "No existe $BASE_DEFCONFIG en el árbol"
ok "Fuentes listas en $WORK"
