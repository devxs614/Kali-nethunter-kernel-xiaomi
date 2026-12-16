#!/usr/bin/env bash
# Fase 5: empaqueta el kernel.
#   - ZIP AnyKernel3 flasheable (vía principal; no necesita nada externo).
#   - boot.img (opcional): boot de la ROM destino con SOLO el kernel sustituido.
#   - Paquete para el MR a kali-nethunter-kernels (<android>/<kernel-id>/Image).
#   - SHA256SUMS.txt
source "$(dirname "$0")/lib.sh"
B="$K/out/arch/arm64/boot"
OUT="${OUT_DIR:-$REPO_ROOT/prebuilt}"
[ -s "$B/Image" ] || die "No hay $B/Image: compila primero (30_build_kernel.sh)"
rm -rf "$OUT"; mkdir -p "$OUT"

KREL="$(cat "$K/out/include/config/kernel.release")"
SHORT="$(git -C "$K" rev-parse --short=7 nh-base)"
ALABEL="a${KSRC_BRANCH%%.*}"                       # 17.0 -> a17, 16.2 -> a16
STAMP="$(date -u +%Y%m%d)"
NAME="NetHunter-${DEVICE_NAME}-${ALABEL}-${STAMP}-${SHORT}"
echo "$NAME" > "$WORK/package_name.txt"

# --- 1) ZIP AnyKernel3 ---------------------------------------------------------
# El boot de mojito/sunny (header v3) lleva la imagen SIN comprimir ("Image",
# BOARD_KERNEL_IMAGE_NAME := Image) y el DTB va en vendor_boot: por eso el ZIP
# lleva "Image" (no Image.gz-dtb) y no toca ni DTB ni dtbo.
STAGE="$WORK/ak3-stage"
rm -rf "$STAGE"; mkdir -p "$STAGE"
rsync -a --exclude '.git*' --exclude 'README.md' "$WORK/AnyKernel3/" "$STAGE/"
cp "$REPO_ROOT/anykernel/anykernel.sh" "$STAGE/anykernel.sh"
cp "$B/Image" "$STAGE/Image"
{
  echo "NetHunter kernel para Redmi Note 10 (mojito/sunny)"
  echo "Linux $KREL"
  echo "Fuente: $KSRC_URL @ $(git -C "$K" rev-parse nh-base) (rama $KSRC_BRANCH)"
  echo "Compilado: $(date -u '+%Y-%m-%d %H:%M UTC')"
} > "$STAGE/version"
( cd "$STAGE" && zip -qr9 -X "$OUT/$NAME-AnyKernel3.zip" . )

# Comprobación del ZIP.
ZL="$(unzip -Z1 "$OUT/$NAME-AnyKernel3.zip")"
for f in Image anykernel.sh META-INF/com/google/android/update-binary tools/ak3-core.sh tools/magiskboot; do
  grep -qx "$f" <<<"$ZL" || die "El ZIP no contiene $f"
done
unzip -p "$OUT/$NAME-AnyKernel3.zip" anykernel.sh | grep -q '^device.name2=sunny$' || die "anykernel.sh sin device.name de mojito/sunny"
unzip -p "$OUT/$NAME-AnyKernel3.zip" anykernel.sh | grep -q '^IS_SLOT_DEVICE=1;' || die "anykernel.sh sin IS_SLOT_DEVICE=1"
cmp -s <(unzip -p "$OUT/$NAME-AnyKernel3.zip" Image) "$B/Image" || die "La Image del ZIP no coincide con la compilada"
ok "ZIP AnyKernel3: $OUT/$NAME-AnyKernel3.zip"

# --- 2) boot.img (opcional) -----------------------------------------------------
STOCK="${STOCK_BOOT_IMG:-$WORK/stock_boot.img}"
if [ ! -f "$STOCK" ] && [ -n "$STOCK_BOOT_URL" ]; then
  download "$STOCK_BOOT_URL" "$WORK/stock_boot.img" "$STOCK_BOOT_SHA256"
  STOCK="$WORK/stock_boot.img"
fi
if [ -f "$STOCK" ]; then
  log "Reempaquetando boot.img a partir de $(basename "$STOCK")"
  git_fetch_pinned "$MKBOOTIMG_URL" "$WORK/mkbootimg" main "$MKBOOTIMG_COMMIT" || die "No pude obtener mkbootimg"
  python3 "$REPO_ROOT/scripts/repack_boot.py" --mkbootimg-dir "$WORK/mkbootimg" \
    --stock "$STOCK" --kernel "$B/Image" --out "$OUT/$NAME-boot.img" \
    --report "$WORK/bootimg_report.txt" || die "Fallo el repack del boot.img"
  cat "$WORK/bootimg_report.txt"
  ok "boot.img: $OUT/$NAME-boot.img"
else
  warn "No hay boot stock de la ROM destino: solo se genera el ZIP AnyKernel3."
  warn "Para el boot.img: deja tu boot.img en work/stock_boot.img o usa STOCK_BOOT_URL."
fi

# --- 3) Paquete para kali-nethunter-kernels -------------------------------------
KP="$WORK/kali-nethunter-kernels-pkg"
rm -rf "$KP"; mkdir -p "$KP/$ANDVER/$KERNEL_ID"
cp "$B/Image" "$KP/$ANDVER/$KERNEL_ID/Image"
cp "$REPO_ROOT/nethunter-device/devices.yml.fragment" "$KP/devices.yml.fragment"
( cd "$KP" && zip -qr9 -X "$OUT/$NAME-kali-nethunter-kernels.zip" . )
ok "Paquete MR Kali: $OUT/$NAME-kali-nethunter-kernels.zip ($ANDVER/$KERNEL_ID/Image)"

# Instalador de kernel generado por el instalador OFICIAL de Kali (60_kali_installer.sh).
if [ -f "$WORK/kali-kernel-installer.zip" ]; then
  cp "$WORK/kali-kernel-installer.zip" "$OUT/$NAME-kali-kernel-installer.zip"
  ok "Instalador de kernel de Kali: $OUT/$NAME-kali-kernel-installer.zip"
fi

# --- 4) Fuente correspondiente (GPL-2.0): serie de parches sobre el commit base ----
PS="$WORK/nethunter-patches"
rm -rf "$PS"; mkdir -p "$PS"
git -C "$K" format-patch -q nh-base..HEAD -o "$PS"
{
  echo "Fuente correspondiente del binario $NAME"
  echo "Base: $KSRC_URL @ $(git -C "$K" rev-parse nh-base) (rama $KSRC_BRANCH)"
  echo "Aplicar en orden con: git am *.patch"
} > "$PS/README.txt"
( cd "$PS" && zip -qr9 -X "$OUT/$NAME-nethunter-patches.zip" . )
ok "Serie de parches (fuente GPL): $OUT/$NAME-nethunter-patches.zip"

# --- 5) Extras y sumas ---------------------------------------------------------------
cp "$B/Image.gz-dtb" "$OUT/$NAME-Image.gz-dtb"
cp "$B/dtbo.img" "$OUT/$NAME-dtbo.img"
[ -f "$WORK/verify.config" ] && cp "$WORK/verify.config" "$OUT/$NAME-config.txt"
( cd "$OUT" && sha256sum -- *.zip *.img *Image* *.txt 2>/dev/null | grep -v SHA256SUMS > SHA256SUMS.txt )
cat "$OUT/SHA256SUMS.txt"
ok "Artefactos en $OUT"
