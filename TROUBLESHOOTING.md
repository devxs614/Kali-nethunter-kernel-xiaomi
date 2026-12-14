# Solución de problemas

## 1. Compilación (CI o local)

Cada ejecución sube **siempre** el artefacto `logs-<android>-<run>` (también si falla) con
`build.log`, `patches_report.txt`, `config_check.txt`, `verify_report.txt` y los logs de
cada parche. Los errores principales aparecen además como **anotaciones** en la página
del run.

| Síntoma | Causa | Qué hacer |
|---|---|---|
| `20_apply_nethunter.sh`: *"El parche obligatorio … no aplica"* | Upstream (ximi-mojito) cambió el código que tocan `add-wifi-injection-4.14` o `add-qcacld-3.0-injection-4.14` | Mira `.smartpatch-<parche>.log`: lista los hunks en `CONFLICTO`. Si es solo contexto desplazado, añade un filtro en `patches/4.14/rebase/<parche>.filter` (como el de rtl8188eus); si es lógica, crea un parche propio en `patches/4.14/`. Mientras tanto, el canal **stable** (commits fijados) sigue compilando. |
| *"N símbolo(s) núcleo no quedaron =y"* | Dependencia de Kconfig no satisfecha (típico: un driver USB-WiFi sin `MAC80211=y`) | Revisa `config_check.txt` y el `.config` final; corrige `config/nethunter_mojito.fragment`. No edites `mojito_defconfig`. |
| `AVISO … pedido y, quedó n` (no núcleo) | Opción opcional que el árbol no ofrece o que depende de otra | No bloquea. Valora si merece la pena y documenta en `INFORME.md`. |
| Un parche opcional sale `OMITIDO (conflicto real)` | El árbol ya trae ese driver o cambió mucho | Es aceptable para drivers opcionales; el informe lo refleja. Si lo quieres, rebásalo con un filtro o un parche propio. |
| `field designator 'needs_full_init'…` (rtl8xxxu) | Backport de stable que el parche rtl8188eus de Kali no contempla | Ya resuelto por `patches/4.14/0001-…`. |
| `undeclared identifier '__fallthrough__'` (rtl8812au) | El árbol ya trae la macro `fallthrough` | Ya resuelto por `patches/4.14/0002-…`. |
| `'wlan_hdd_frame_inject.h' file not found` (qcacld) | Este árbol aplana los includes de qcacld en `inc/` con enlaces simbólicos | Ya resuelto por `patches/4.14/0003-…`. Si Kali añade más cabeceras al parche, enlázalas igual. |
| `ld.lld: duplicate symbol: rtw_regd_init` / `rtw_sec_write_cam` | rtl88xxau y rtw88 built-in a la vez exportan los mismos nombres | Ya resuelto por `patches/4.14/0004-…` (renombra las copias de rtl88xxau). |
| `ld.lld: undefined symbol: is_broadcast_mac_addr` | `extern __inline` (gnu89) en rtl88xxau no emite copia y ThinLTO no siempre inlinea | Ya resuelto por `patches/4.14/0005-…` (`static __inline`). |
| Error de **CFI/LTO** en un driver (tipo de puntero a función incompatible) | Driver fuera de árbol no "limpio" para CFI | Corrige el prototipo en un parche propio. Diagnóstico temporal: lanza el workflow con `cfi_mode = permissive`. **No** desactives `CFI_CLANG` ni LTO. |
| `yylloc` duplicado en dtc | Lexer antiguo con GCC/Clang modernos | No aplica en este árbol: genera `dtc-lexer` desde `dtc-lexer.l`, que ya trae el arreglo (por eso `fix-yylloc` sale omitido). |
| `clang: command not found` | Toolchain no descargado | `scripts/05_fetch_toolchain.sh`; comprueba que `android.googlesource.com` responde. |
| Disco lleno / OOM en el runner | Árbol + LTO son pesados | El workflow ya libera ~20 GB al inicio. Localmente: ≥ 25 GB libres y ≥ 8 GB de RAM. |

Reproducir en local (Ubuntu 22.04/24.04):
```bash
bash scripts/00_setup_env.sh && bash scripts/05_fetch_toolchain.sh
bash scripts/10_fetch_sources.sh && bash scripts/20_apply_nethunter.sh
bash scripts/30_build_kernel.sh && bash scripts/50_verify.sh && bash scripts/40_package.sh
# Android 16:   KSRC_BRANCH=16.2 ANDVER=sixteen WORK=$PWD/work16 bash scripts/10_fetch_sources.sh ...
# Punta de rama: CHANNEL=nightly bash scripts/10_fetch_sources.sh ...
```

## 2. Arranque y uso (en el teléfono)

### Bootloop o se queda en el logo
1. **Recupera el arranque:**
   ```bash
   fastboot flash boot boot_rom.img       # el boot.img de tu ROM (o tu magisk_patched.img)
   fastboot reboot
   ```
   En A/B, si un slot no arranca: `fastboot --set-active=a` (o `b`).
2. **Recoge el log** del intento fallido desde el sistema que sí arranca:
   ```bash
   adb shell su -c 'cat /sys/fs/pstore/console-ramoops-0' > last_kmsg.txt
   adb shell su -c dmesg > dmesg.txt
   ```
   Si hubo *kernel panic* en pantalla, hazle una foto.
3. **Lectura típica:**
   - *Pánico muy temprano, sin logcat:* imagen o DTB incorrectos. Usa el **ZIP AnyKernel3**
     (solo cambia el kernel y hereda DTB, dtbo, ramdisk y cmdline de tu ROM) o un
     `boot.img` generado **a partir del de tu ROM** (`repack_boot.py`).
   - *Se queda en el logo:* kernel y ROM de **generaciones distintas** (A17 vs A16).
     Usa el ZIP `a17` con ROMs Android 17 y `a16` con Android 16.
   - *Reinicia en bucle tras unos segundos:* posible pánico de un driver. Abre una
     incidencia con `last_kmsg.txt`.

### Sin WiFi tras flashear (dirty flash)
En el gestor de archivos del recovery borra `/data/system/package_cache`, limpia
Dalvik/ART cache y reinicia (problema conocido de la comunidad mojito, no del kernel).

### Audio o cámara fallan
Señal de mezclar kernel y ROM de ramas distintas, o de una ROM que lo tiene roto de por
sí (compruébalo con el kernel de la ROM). Este kernel no modifica `techpack`, DTB ni
drivers de cámara/audio.

### HID / BadUSB no funciona
- `adb shell su -c 'zcat /proc/config.gz | grep USB_CONFIGFS_F_HID'` debe dar `=y`.
- `adb shell su -c 'ls -l /dev/hidg*'` con el ataque HID activo.
- La cmdline debe conservar `androidboot.usbcontroller=a600000.dwc3` (el ZIP AnyKernel3 no
  la toca; un `boot.img` hecho con `repack_boot.py` tampoco).
- Prueba otro cable USB-C (de datos, no solo carga) y otro puerto del PC.

### El WiFi interno no entra en modo monitor / la inyección falla
Limitación conocida de `qcacld-3.0` en muchos Snapdragon: el parche de inyección de
kimocoder/aircrack-ng da soporte **parcial**. Para auditoría seria usa un **adaptador USB**
(AR9271, RTL8812AU…). No es un fallo del build.

### El teléfono se reinicia al conectar un adaptador USB WiFi concreto
Posible violación de **CFI** en un driver fuera de árbol (rtl88xxau/rtw88/rtl8188eus).
1. Guarda `last_kmsg.txt` tras el reinicio y busca `CFI failure`.
2. Mientras se corrige: compila con **Actions → Run workflow → `cfi_mode = permissive`**.
   CFI sigue compilado pero solo avisa en `dmesg` en vez de provocar pánico.
3. Abre una incidencia con el log para arreglar el prototipo y volver a `strict`.

### Un adaptador no aparece (`iw dev` no muestra `wlan1`)
- `dmesg | grep -i -E 'usb|firmware'` al conectarlo. `Direct firmware load ... failed`
  significa que falta el firmware: cópialo a `/vendor/firmware` (ver la guía, sección 5).
- `lsusb` para ver el VID:PID e identificar el chip (`0cf3:9271` = AR9271,
  `0bda:8812` = RTL8812AU, `148f:3070` = RT3070, `0bda:8179` = RTL8188EUS).
- Alimentación: usa un cable en Y o un hub alimentado si el adaptador consume mucho.

## 3. Reglas de oro

- Guarda el `boot.img` de tu ROM **antes** de flashear nada.
- Ten `fastboot` listo en el PC: `fastboot flash boot boot_rom.img` siempre te devuelve
  a un sistema que arranca.
- Nunca re-bloquees el bootloader con un kernel o ROM no-stock.
