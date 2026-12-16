#!/usr/bin/env bash
# Fase 8: comprueba el paquete del MR con el INSTALADOR OFICIAL de Kali.
#   1) devices.yml oficial (commit fijado) + nuestra entrada (orden alfabético)
#   2) kernels/<android>/<kernel-id>/Image
#   3) kali-nethunter-installer: build.py -i -k <kernel-id> (instalador de kernel)
#   4) el ZIP generado lleva nuestra Image y nuestros device.name
# Resultado: $WORK/kali-kernel-installer.zip (40_package.sh lo publica si existe).
source "$(dirname "$0")/lib.sh"
B="$K/out/arch/arm64/boot"
FRAG="$REPO_ROOT/nethunter-device/devices.yml.fragment"
KI="$WORK/kali-nethunter-installer"
LOG="$WORK/kali_installer.log"
[ -s "$B/Image" ] || die "No hay $B/Image: compila primero"
rm -f "$WORK/kali-kernel-installer.zip"

installer_commit="$( [ "$CHANNEL" = stable ] && echo "$KALI_INSTALLER_COMMIT" )"
git_fetch_pinned "$KALI_INSTALLER_URL" "$KI" main "$installer_commit" || die "No pude clonar kali-nethunter-installer"
rm -rf "$KI/kernels" "$KI"/kernel-nethunter-*.zip
mkdir -p "$KI/kernels/$ANDVER/$KERNEL_ID"

# devices.yml oficial (fijado por commit y SHA256 en el canal stable).
if [ "$CHANNEL" = stable ]; then
  download "https://gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-kernels/-/raw/$KALI_KERNELS_COMMIT/devices.yml" \
    "$WORK/kali-devices.yml" "$KALI_DEVICES_YML_SHA256"
else
  download "https://gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-kernels/-/raw/main/devices.yml" "$WORK/kali-devices.yml"
fi
python3 -I - "$WORK/kali-devices.yml" "$FRAG" "$KI/kernels/devices.yml" <<'PY'
import re, sys, yaml
src, frag, out = sys.argv[1:]
lines = open(src).read().split('\n')
if any(l.startswith('- mojito:') for l in lines):
    sys.exit("devices.yml oficial ya contiene '- mojito:'; revisa si el MR ya se aceptó")
names = [(i, l[2:].split(':')[0]) for i, l in enumerate(lines) if re.match(r'^- [A-Za-z0-9_.-]+:', l)]
# El fichero es casi alfabético (con alguna entrada fuera de sitio): de los huecos
# "anterior < mojito < siguiente", el del vecino anterior más cercano (p. ej. tras mocha).
gaps = [(names[k][1].lower(), names[k + 1][0]) for k in range(len(names) - 1)
        if names[k][1].lower() < 'mojito' < names[k + 1][1].lower()]
nxt = max(gaps)[1] if gaps else len(lines)
new = lines[:nxt] + open(frag).read().rstrip('\n').split('\n') + lines[nxt:]
open(out, 'w').write('\n'.join(new))
data = yaml.safe_load('\n'.join(new))
print(f"devices.yml: entrada insertada en la línea {nxt + 1}; {len(data)} dispositivos, YAML válido")
PY
cp "$B/Image" "$KI/kernels/$ANDVER/$KERNEL_ID/Image"

# El instalador no tiene flag para todas las versiones (p. ej. no hay --seventeen):
# si no existe, build.py autoselecciona la única carpeta de versión que contiene el id.
flag=""
grep -q -- "\"--$ANDVER\"" "$KI/build.py" && flag="--$ANDVER"
log "kali-nethunter-installer @ $(git -C "$KI" rev-parse --short HEAD): build.py -i -k $KERNEL_ID ${flag:-(autoselección: $ANDVER)}"
( cd "$KI" && python3 build.py -i -k "$KERNEL_ID" $flag ) > "$LOG" 2>&1 || { tail -30 "$LOG" >&2; die "build.py del instalador de Kali falló (ver $LOG)"; }

ZIP="$(ls -t "$KI"/kernel-nethunter-*-"$KERNEL_ID"-"$ANDVER".zip 2>/dev/null | head -1)"
[ -f "$ZIP" ] || die "build.py no generó kernel-nethunter-*-$KERNEL_ID-$ANDVER.zip"
cmp -s <(unzip -p "$ZIP" Image) "$B/Image" || die "La Image del instalador de Kali no es la compilada"
unzip -p "$ZIP" anykernel.sh | grep -q '^device.name1=mojito$' || die "anykernel.sh de Kali sin device.name1=mojito"
unzip -p "$ZIP" anykernel.sh | grep -q '^device.name2=sunny$'  || die "anykernel.sh de Kali sin device.name2=sunny"
cp "$ZIP" "$WORK/kali-kernel-installer.zip"
ok "Instalador oficial de Kali OK: $(basename "$ZIP") ($(unzip -Z1 "$ZIP" | grep -c 'firmware/') ficheros de firmware incluidos)"
