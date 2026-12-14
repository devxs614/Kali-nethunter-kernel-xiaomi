#!/usr/bin/env bash
# Fase 6: verificación ESTÁTICA del binario (no sustituye la prueba en el teléfono).
#   1) cadena "Linux version" con el LOCALVERSION NetHunter
#   2) .config embebido (IKCONFIG) extraído del propio Image: símbolos núcleo =y
#   3) el .config embebido es idéntico al fusionado en la fase 3
#   4) los drivers/parches realmente están enlazados (símbolos en vmlinux)
#   5) LTO/CFI siguen activos
source "$(dirname "$0")/lib.sh"
B="$K/out/arch/arm64/boot"
IMG="$B/Image"
REPORT="$WORK/verify_report.txt"
[ -s "$IMG" ] || die "No hay $IMG"
: > "$REPORT"
fail=0
pass() { ok "$*"; echo "OK    $*" >> "$REPORT"; }
bad()  { warn "$*"; echo "FALLA $*" >> "$REPORT"; fail=$((fail+1)); }

# 1) Versión
VER="$(strings "$IMG" | grep -m1 -E '^Linux version [0-9]' || true)"
echo "$VER" > "$WORK/verify_version.txt"
case "$VER" in
  *"$LOCALVERSION_NH"*) pass "versión: $VER" ;;
  *) bad "la cadena de versión no contiene $LOCALVERSION_NH: '$VER'" ;;
esac

# 2) IKCONFIG embebido
"$K/scripts/extract-ikconfig" "$IMG" > "$WORK/verify.config" 2>/dev/null || true
[ -s "$WORK/verify.config" ] || die "No pude extraer IKCONFIG de $IMG"
# El árbol original incrustaba mojito-stock_defconfig (4.14.190) en vez del .config
# real; el parche propio 0006 lo corrige. Si reaparece, que se vea claramente.
KV="$(make -s -C "$K" kernelversion 2>/dev/null || true)"
if ! grep -q "Linux/arm64 ${KV%%-*}" "$WORK/verify.config"; then
  bad "IKCONFIG no es el de este build (cabecera: $(sed -n 3p "$WORK/verify.config"))"
fi
while read -r s; do
  if grep -qx "CONFIG_${s}=y" "$WORK/verify.config"; then pass "CONFIG_${s}=y"
  else bad "CONFIG_${s} no es =y en el binario"; fi
done < <(core_symbols)

# 3) Coherencia con el .config del build
if diff -q <(grep '^CONFIG_' "$WORK/verify.config") <(grep '^CONFIG_' "$K/out/.config") >/dev/null; then
  pass "IKCONFIG idéntico al .config compilado ($(grep -c '^CONFIG_' "$WORK/verify.config") símbolos)"
else
  bad "IKCONFIG difiere del .config compilado"
fi

# 4) Drivers y parches enlazados de verdad (símbolos en vmlinux)
SYMS="$WORK/vmlinux.syms"
llvm-nm "$K/out/vmlinux" 2>/dev/null | awk '{print $NF}' > "$SYMS" || cp "$K/out/System.map" "$SYMS"
symcheck() { # symcheck <descripción> <regex>
  local n; n=$(grep -c -E "$2" "$SYMS" || true)
  if [ "$n" -gt 0 ]; then pass "$1 ($n símbolos /$2/)"; else bad "$1: no hay símbolos /$2/"; fi
}
symcheck "inyección qcacld-3.0 (parche Kali)"           '^hdd_frame_inject'
symcheck "mac80211"                                     '^ieee80211_tx_prepare_skb$|^ieee80211_register_hw$'
symcheck "ath9k_htc (AR9271)"                           '^ath9k_htc_'
symcheck "rtl8xxxu + RTL8188EUS (parche Kali)"          '^rtl8188e'
symcheck "rtl88xxau aircrack-ng (parche Kali)"          'rtl8812a|rtl8821a'
symcheck "rtw88 (parche Kali)"                          '^rtw_usb|^rtw8822b'
symcheck "mt7601u"                                      '^mt7601u_'
symcheck "rt2800usb"                                    '^rt2800usb_'
symcheck "gadget HID (configfs)"                        '^hidg_|f_hid'
symcheck "Bluetooth RFCOMM"                             '^rfcomm_'
symcheck "Bluetooth VHCI (BT interno vía bluebinder)"   '^vhci_'
symcheck "CAN"                                          '^can_rx_register$'
symcheck "NFS cliente/servidor"                         '^nfs_fs_type$|^nfsd_'
symcheck "RTL-SDR"                                      '^rtl2832_sdr'

# 5) Endurecimiento intacto
for s in LTO_CLANG CFI_CLANG; do
  grep -qx "CONFIG_${s}=y" "$WORK/verify.config" && pass "CONFIG_${s}=y (se mantiene)" || bad "CONFIG_${s} desactivado"
done
if grep -qx 'CONFIG_CFI_PERMISSIVE=y' "$WORK/verify.config"; then
  warn "CFI en modo PERMISIVO (CFI_MODE=permissive)"; echo "AVISO CFI_PERMISSIVE=y" >> "$REPORT"
fi

echo
log "Informe: $REPORT"
grep -v '^OK' "$REPORT" > "$WORK/verify_issues.txt" || true
gh_annotate warning "$WORK/verify_issues.txt"
[ "$fail" -eq 0 ] || die "$fail comprobación(es) fallaron"
ok "Verificación estática superada"
