#!/usr/bin/env bash
# Fase 2-3: aplica los parches NetHunter (Kali + propios) y genera
# nethunter_mojito_defconfig fusionando config/nethunter_mojito.fragment.
# Idempotente: cada ejecución parte del commit base del kernel.
source "$(dirname "$0")/lib.sh"
PB="$WORK/kali-nethunter-kernel-builder/patches/4.14"
OWN="$REPO_ROOT/patches/4.14"
FRAG="$REPO_ROOT/config/nethunter_mojito.fragment"
REPORT="$WORK/patches_report.txt"
: "${CFI_MODE:=strict}"   # strict | permissive (ver TROUBLESHOOTING.md)

[ -d "$K/.git" ] || die "No existe $K; ejecuta antes scripts/10_fetch_sources.sh"
cd "$K"
grep -qx 'out/' .git/info/exclude 2>/dev/null || echo 'out/' >> .git/info/exclude

# --- 0) Volver al commit base (idempotencia) ---------------------------------
if git rev-parse -q --verify refs/tags/nh-base >/dev/null; then
  log "Restaurando el árbol al commit base (nh-base)"
  git reset -q --hard nh-base
  git clean -q -fdx -e out
else
  git tag nh-base HEAD
fi
: > "$REPORT"

# --- 1) Parches ---------------------------------------------------------------
# apply_patch <fichero> <etiqueta> <required:0|1>
apply_patch() {
  local file="$1" name="$2" required="$3" src tmp log_file rc safe
  src="$file"
  safe="${name//\//_}"   # nombre apto para ficheros (propio/x.patch -> propio_x.patch)
  if [ ! -f "$src" ]; then
    echo "AUSENTE    $name" >> "$REPORT"
    [ "$required" = 1 ] && die "Falta el parche obligatorio $name"
    warn "No existe $name, lo omito"; return 0
  fi
  # Filtro de rebase propio (adapta contexto al árbol 4.14.357), si existe.
  if [ -x "$OWN/rebase/$name.filter" ]; then
    tmp="$WORK/.rebased-$safe"
    "$OWN/rebase/$name.filter" < "$file" > "$tmp"
    src="$tmp"
    log "Usando filtro de rebase para $name"
  fi
  log_file="$WORK/.smartpatch-$safe.log"
  set +e
  python3 "$REPO_ROOT/scripts/smartpatch.py" "$src" --report "$log_file.detail" > "$log_file" 2>&1
  rc=$?
  set -e
  if [ $rc -eq 0 ]; then
    git add -A
    commit_patch "$file" "$name"
    if grep -q '^CLEAN' "$log_file"; then
      echo "APLICADO   $name" >> "$REPORT"; ok "Aplicado $name"
    else
      local n; n=$(grep -c '^OMITIDO' "$log_file" || true)
      echo "APLICADO   $name ($n hunk(s) ya presentes en el árbol omitidos)" >> "$REPORT"
      sed 's/^/           /' "$log_file.detail" >> "$REPORT"
      ok "Aplicado $name ($n hunk(s) ya presentes omitidos)"
    fi
  else
    if grep -q '^CONFLICTO' "$log_file" && ! grep '^CONFLICTO' "$log_file" | grep -qv 'no existe en este árbol'; then
      echo "OMITIDO    $name (no aplicable: el árbol no tiene el fichero que corrige)" >> "$REPORT"
    else
      echo "OMITIDO    $name (conflicto real; ver detalle)" >> "$REPORT"
    fi
    grep '^CONFLICTO' "$log_file" | sed 's/^/           /' >> "$REPORT" || true
    if [ "$required" = 1 ]; then
      cat "$log_file" >&2
      die "El parche obligatorio $name no aplica: hay que rebasarlo (ver TROUBLESHOOTING.md)"
    fi
    warn "NO aplica: $name (conflicto real). Omitido."
  fi
}

# commit_patch <fichero> <etiqueta>: commitea lo aplicado conservando autor, fecha y
# mensaje originales si el parche es de tipo git format-patch (respeta la autoría).
commit_patch() {
  local file="$1" name="$2" info author email subj date msg="$WORK/.mailinfo-msg"
  info="$(git mailinfo "$msg" /dev/null < "$file" 2>/dev/null || true)"
  author="$(sed -n 's/^Author: //p' <<<"$info")"
  email="$(sed -n 's/^Email: //p' <<<"$info")"
  subj="$(sed -n 's/^Subject: //p' <<<"$info")"
  date="$(sed -n 's/^Date: //p' <<<"$info")"
  if [ -n "$author" ] && [ -n "$email" ] && [ -n "$subj" ]; then
    { echo "$subj"; echo; cat "$msg"; echo; echo "[NetHunter mojito] $name aplicado por scripts/20_apply_nethunter.sh"; } > "$WORK/.commit-msg"
    git commit -q --author="$author <$email>" ${date:+--date="$date"} -F "$WORK/.commit-msg" || true
  else
    git commit -q -m "nethunter: $name" -m "Aplicado por scripts/20_apply_nethunter.sh" || true
  fi
}

# Orden: fixes de compilación -> inyección -> drivers externos -> BT.
# required=1: sin él no hay "Full NetHunter" y el build se detiene.
apply_patch "$PB/fix-yylloc.dtc-lexer.lex.c_shipped.patch"        fix-yylloc.dtc-lexer.lex.c_shipped.patch 0
apply_patch "$PB/fix-thread_info.h-compile-time-errors.patch"     fix-thread_info.h-compile-time-errors.patch 0
apply_patch "$PB/fix-ath9k-naming-conflict.patch"                 fix-ath9k-naming-conflict.patch 0
apply_patch "$PB/add-wifi-injection-4.14.patch"                   add-wifi-injection-4.14.patch 1
apply_patch "$PB/add-qcacld-3.0-injection-4.14.patch"             add-qcacld-3.0-injection-4.14.patch 1
apply_patch "$PB/add-rtl8188eus-to-rtl8xxxu-drivers.patch"        add-rtl8188eus-to-rtl8xxxu-drivers.patch 0
apply_patch "$PB/add-rtl88xxau-5.6.4.2-drivers.patch"             add-rtl88xxau-5.6.4.2-drivers.patch 0
apply_patch "$PB/add-rtw88-drivers-4.14.patch"                    add-rtw88-drivers-4.14.patch 0
apply_patch "$PB/add-ub500-to-btusb.patch"                        add-ub500-to-btusb.patch 0

# Parches propios del repo (fixes específicos de este árbol), en orden.
shopt -s nullglob
for p in "$OWN"/*.patch; do
  apply_patch "$p" "propio/$(basename "$p")" 1
done
shopt -u nullglob

# --- 2) Configuración ---------------------------------------------------------
log "Generando .config base ($BASE_DEFCONFIG)"
rm -rf out && mkdir -p out
kmake "$BASE_DEFCONFIG" >/dev/null

EXTRA="$WORK/.nethunter_extra.fragment"
{
  echo "CONFIG_LOCALVERSION=\"$LOCALVERSION_NH\""
  if [ "$CFI_MODE" = permissive ]; then
    echo "CONFIG_CFI_PERMISSIVE=y"
  else
    echo "# CONFIG_CFI_PERMISSIVE is not set"
  fi
} > "$EXTRA"

log "Fusionando $(basename "$FRAG") + ajustes (LOCALVERSION, CFI_MODE=$CFI_MODE)"
ARCH=arm64 scripts/kconfig/merge_config.sh -m -O out out/.config "$FRAG" "$EXTRA" > "$WORK/merge_config.log" 2>&1 \
  || { cat "$WORK/merge_config.log"; die "merge_config.sh falló"; }
kmake olddefconfig >/dev/null

# Comprobar cada símbolo pedido contra el .config resultante.
CHECK="$WORK/config_check.txt"; : > "$CHECK"
bad_core=0; bad_opt=0
while IFS= read -r line; do
  case "$line" in
    CONFIG_*=*) sym="${line%%=*}"; want="${line#*=}" ;;
    "# CONFIG_"*" is not set") sym="${line#\# }"; sym="${sym%% *}"; want="n" ;;
    *) continue ;;
  esac
  got="$(grep -E "^${sym}=" out/.config | head -1 | cut -d= -f2- || true)"
  [ -z "$got" ] && got="n"
  if [ "$got" = "$want" ]; then
    echo "OK    $sym=$got" >> "$CHECK"
  else
    if core_symbols | grep -qx "${sym#CONFIG_}"; then
      echo "FALLA $sym: pedido $want, quedó $got  [NÚCLEO]" >> "$CHECK"; bad_core=$((bad_core+1))
    else
      echo "AVISO $sym: pedido $want, quedó $got" >> "$CHECK"; bad_opt=$((bad_opt+1))
    fi
  fi
done < <(cat "$FRAG" "$EXTRA")
grep -v '^OK' "$CHECK" > "$WORK/config_check_issues.txt" || true
cat "$WORK/config_check_issues.txt"
gh_annotate warning "$WORK/config_check_issues.txt"
[ "$bad_core" -eq 0 ] || die "$bad_core símbolo(s) núcleo no quedaron =y (ver $CHECK)"
[ "$bad_opt" -eq 0 ] || warn "$bad_opt símbolo(s) opcionales no quedaron como se pidió (ver $CHECK)"

# defconfig mínimo y versionado dentro del árbol.
kmake savedefconfig >/dev/null
cp out/defconfig "arch/arm64/configs/$NH_DEFCONFIG"
cp out/.config "$WORK/nethunter.config"
git add "arch/arm64/configs/$NH_DEFCONFIG"
git commit -q -m "nethunter: $NH_DEFCONFIG (mojito_defconfig + nethunter_mojito.fragment)"
ok "Parches + config aplicados. Resumen de parches en $REPORT:"
cat "$REPORT"
gh_annotate notice "$REPORT"
