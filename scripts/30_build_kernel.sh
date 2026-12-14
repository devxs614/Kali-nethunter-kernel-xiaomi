#!/usr/bin/env bash
# Fase 4: compila el kernel NetHunter (Clang/LLVM, LTO + CFI) y los DTB/DTBO.
source "$(dirname "$0")/lib.sh"
[ -f "$K/arch/arm64/configs/$NH_DEFCONFIG" ] || die "Falta $NH_DEFCONFIG: ejecuta scripts/20_apply_nethunter.sh"
require clang; require ld.lld

# Marca de tiempo fija = fecha del commit base del kernel (cadena "Linux version" estable).
if [ -z "$KBUILD_BUILD_TIMESTAMP" ]; then
  KBUILD_BUILD_TIMESTAMP="$(git -C "$K" log -1 --format=%cd --date=rfc2822 nh-base 2>/dev/null || date -R)"
fi
export KBUILD_BUILD_TIMESTAMP

# ccache (si está disponible y no se desactiva con USE_CCACHE=0).
if [ "${USE_CCACHE:-1}" = 1 ] && command -v ccache >/dev/null 2>&1; then
  export CC_WRAPPER=ccache
  export CCACHE_DIR="${CCACHE_DIR:-$HOME/.ccache}"
  export CCACHE_COMPILERCHECK=content CCACHE_BASEDIR="$K" CCACHE_NOHASHDIR=1
  ccache -M "${CCACHE_MAXSIZE:-6G}" >/dev/null
  ccache -z >/dev/null
  log "ccache activo en $CCACHE_DIR"
fi

cd "$K"
rm -rf out && mkdir -p out

log "Generando .config desde $NH_DEFCONFIG"
kmake "$NH_DEFCONFIG" >/dev/null
if [ -f "$WORK/nethunter.config" ] && ! diff -q <(grep '^CONFIG_' "$WORK/nethunter.config") <(grep '^CONFIG_' out/.config) >/dev/null; then
  diff <(grep '^CONFIG_' "$WORK/nethunter.config") <(grep '^CONFIG_' out/.config) | head -20 || true
  die "El .config regenerado desde $NH_DEFCONFIG no coincide con el fusionado"
fi

log "Compilando kernel + DTB/DTBO con $JOBS hilos (LTO/CFI: puede tardar 30-90 min)"
start=$(date +%s)
set +e
kmake all Image 2>&1 | tee "$WORK/build.log" | grep -E --line-buffered '^\s+(LD|LTO|OBJCOPY|GZIP|CAT|DTBO|DTB)\s|error:|Error [0-9]'
rc=${PIPESTATUS[0]}
set -e
mins=$(( ($(date +%s) - start) / 60 ))
if [ "$rc" -ne 0 ]; then
  warn "Primer error del build:"
  { grep -n -m8 -B2 -A2 -E 'error:|Error [0-9]|undefined reference|ld.lld: error' "$WORK/build.log" \
      || tail -40 "$WORK/build.log"; } > "$WORK/build_errors.txt"
  cat "$WORK/build_errors.txt" >&2
  gh_annotate error "$WORK/build_errors.txt"
  die "La compilación falló tras ${mins} min (log completo en $WORK/build.log)"
fi
[ "${CC_WRAPPER:-}" = ccache ] && ccache -s | grep -E 'Hits|Misses|hit rate' || true

B=out/arch/arm64/boot
for f in Image Image.gz Image.gz-dtb dtbo.img dtb.img; do
  [ -s "$B/$f" ] || die "No se generó $B/$f"
done
# DTB de la placa (mojito usa el sm6150 + overlay sm6150-idp, board-id 34).
mkdir -p out/dtb
[ -f "$B/dts/qcom/sm6150.dtb" ] && cp "$B/dts/qcom/sm6150.dtb" out/dtb/sm6150.dtb
ls -la "$B"/Image* "$B"/dtbo.img "$B"/dtb.img
ok "Compilación terminada en ${mins} min"
