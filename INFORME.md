# Informe técnico — Kernel NetHunter para Redmi Note 10 (mojito / sunny)

Memoria del proyecto: qué se construyó, con qué, qué se verificó, qué falta probar en el
teléfono y los riesgos. Fecha de este informe: **14-dic-2026**.

## 1. Resumen

- Kernel **Linux 4.14.357-openela** de `ximi-mojito` con **Full NetHunter**: inyección
  mac80211 + qcacld-3.0, gadget USB (HID/RNDIS/ACM/mass-storage), drivers USB-WiFi
  externos, BT-Arsenal (RFCOMM + VHCI), CAN, SDR, NFS, USB-serie, SYSVIPC.
- Compilado con **AOSP Clang 20** manteniendo **ThinLTO + CFI** del árbol.
- **9 parches de Kali** procesados (8 aplicados, 1 innecesario en este árbol) + **6 arreglos propios**.
- **145/145** opciones pedidas quedan como se pidió; **28/28** símbolos núcleo `=y` en el
  binario y **46/46** comprobaciones estáticas superadas.
- Entregables: ZIP AnyKernel3 (`a17` y `a16`), paquete para `kali-nethunter-kernels`,
  instalador de kernel generado con el **instalador oficial de Kali**, serie de parches GPL,
  config embebida, `SHA256SUMS.txt`; `boot.img` bajo demanda.
- **Releases publicadas:** [`build-7`](https://github.com/devxs614/Kali-nethunter-kernel-xiaomi/releases/tag/build-7)
  (15-dic-2026, `main` @ `2923daa`) y [`build-9`](https://github.com/devxs614/Kali-nethunter-kernel-xiaomi/releases/tag/build-9)
  (16-dic-2026, `main` @ `4fb1395`: añade `…-kali-kernel-installer.zip` e ids `mojito-los`/`mojito-16`).
- **Pendiente:** pruebas en el teléfono ([PRUEBAS.md](PRUEBAS.md)) y, con sus resultados,
  el *merge request* a Kali.

## 1b. Resultado del build de validación (local, mismo script que el CI)

Pipeline completo `20 → 30 → 50 → 40` desde árbol limpio, rama `17.0` @ `d2a630c`: **EXIT 0**.

| Artefacto | Tamaño |
|---|---|
| `Image` (sin comprimir, la que va en el ZIP y en el paquete Kali) | 48 742 424 B |
| `Image.gz-dtb` | 17 715 804 B |
| `dtbo.img` / `dtb.img` (sin cambios de DTS) | 973 070 B / 349 235 B |
| `…-AnyKernel3.zip` | ~20,5 MB |

- Cadena de versión: `Linux version 4.14.357-openela-NetHunter-mojito (nethunter@mojito-ci) (… clang version 20.0.0 …, LLD 20.0.0) #… SMP PREEMPT Mon, 14 Dec 2026 19:02:57 +0800`.
- `50_verify.sh`: **46/46 OK** — cadena de versión, 28 símbolos núcleo `=y` en el IKCONFIG
  extraído del `Image`, IKCONFIG idéntico al `.config` compilado (1934 símbolos), y
  símbolos enlazados de: inyección qcacld (`hdd_frame_inject*`), mac80211, ath9k_htc,
  rtl8xxxu+8188eus, rtl88xxau, rtw88, mt7601u, rt2800usb, gadget HID, RFCOMM, VHCI, CAN,
  NFS, RTL-SDR; `LTO_CLANG=y` y `CFI_CLANG=y` intactos.
- El `.config` final difiere de `mojito_defconfig` en 190 opciones (nuevas o cambiadas).
- ZIP comprobado: contiene `Image` (idéntica byte a byte a la compilada), `anykernel.sh`
  con `device.name*` de mojito/sunny e `IS_SLOT_DEVICE=1`, `META-INF` y `tools/` de AK3.
- `repack_boot.py` probado con imágenes sintéticas header v2 y v3 (solo cambia el
  kernel; rechaza imágenes que exceden la partición). **No** se ha probado con el
  `boot.img` real de una ROM mojito: no hay descargas públicas de esas builds.
- Rama `16.2` (Android 16) @ `c75f1d2`: mismo pipeline completo, **EXIT 0**: los mismos
  15 parches (9 de Kali procesados + 6 propios), 145/145 opciones OK y **46/46**
  comprobaciones estáticas. Binario distinto del de A17 (otro árbol y otra config).


## 1c. CI (GitHub Actions, `ubuntu-24.04`)

| Commit | Android 17 (`17.0`) | Android 16 (`16.2`) | Nota |
|---|---|---|---|
| `b86df85` (todos los arreglos) | ✅ 24 min | ✅ 20 min | Build en frío: dependencias, toolchain, clonado, parches, LTO/CFI, verificación y empaquetado |
| `b41e111` (estado final de la rama) | ✅ 7 min | ✅ 7,5 min | Con ccache persistente |

Cada run sube `nethunter-mojito-<android>-<n>` (ZIP AnyKernel3, paquete Kali, serie de
parches, config, `SHA256SUMS.txt`) y `logs-<android>-<n>`.

**Release `build-7`** (push a `main` @ `2923daa`, 15-dic-2026): A17 ✅ y A16 ✅, release
publicada con 13 ficheros. Comprobado descargando de la release: el ZIP `a17` coincide con
`SHA256SUMS.txt`, lleva `Linux 4.14.357-openela-NetHunter-mojito`, `device.name1=mojito`,
`device.name2=sunny` e `IS_SLOT_DEVICE=1`.

**Release `build-9`** (push a `main` @ `4fb1395`, 16-dic-2026): A17 ✅ y A16 ✅, 15 ficheros
(los anteriores + `…-kali-kernel-installer.zip` de cada versión). Comprobado descargando
de la release: el instalador de Kali `a17` coincide con `SHA256SUMS.txt` y lleva nuestra
`Image`, `device.name1=mojito`, `device.name2=sunny` y `do.modules=0`.

## 1d. Validación con el instalador oficial de Kali (§12.3, paso 4)

`scripts/60_kali_installer.sh` (también en el CI) toma `kali-nethunter-installer` @
`07426bc` y el `devices.yml` oficial @ `820d5c1` (SHA256 fijado), inserta nuestra entrada
en su sitio alfabético (tras `mocha`; el fichero completo, 130 dispositivos, sigue siendo
YAML válido), coloca `<android>/<id>/Image` y ejecuta `build.py -i`:

| Kernel id | Comando | Resultado |
|---|---|---|
| `mojito-los` (A17) | `build.py -i -k mojito-los` | ✅ `kernel-nethunter-…-mojito-los-seventeen.zip` |
| `mojito-16` (A16) | `build.py -i -k mojito-16 --sixteen` | ✅ `kernel-nethunter-…-mojito-16-sixteen.zip` |

En ambos, la `Image` es idéntica byte a byte a la compilada, `anykernel.sh` lleva nuestros
`device.name`, `kernel.string` y `do.modules=0`, e incluye 181 ficheros de firmware de
adaptadores USB. Hallazgos que cambiaron el paquete:

- El instalador **no tiene `--seventeen`**; solo autoselecciona la versión si el id está en
  una única carpeta → se pasa a **dos ids** (`mojito-los` A17, `mojito-16` A16).
- Ya no usa `block`/`slot_device`: detecta `boot_a`/`boot_b` por `androidboot.slot_suffix`
  (correcto en mojito). La clave nueva `boot_partition` no se usa (en A/B no existe
  `by-name/boot` sin sufijo).
- Nuestro ZIP AnyKernel3 sí usa `BLOCK=…/by-name/boot` + `IS_SLOT_DEVICE=1`: AnyKernel3
  resuelve `target=$BLOCK$SLOT` → `boot_a`/`boot_b` (comprobado en su `ak3-core.sh`).

## 2. Entorno y procedencia (canal `stable`)

| Pieza | Origen | Commit |
|---|---|---|
| Kernel A17 | `github.com/ximi-mojito/android_kernel_xiaomi_mojito` rama `17.0` | `d2a630cf0007a398977af92ec63a8aa1a9ebedad` (14-dic-2026) |
| Kernel A16 | misma, rama `16.2` | `c75f1d2f076fcffd6da8989ae61e7818064250e7` (28-sep-2026) |
| Respaldo | `github.com/backslashxx/mojito_krenol` (mismas ramas y SHAs) | — |
| Kali kernel-builder | `gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-kernel-builder` `main` | `e49544f3dea44724f354aa6fce76a59e781b18e7` |
| AnyKernel3 | `github.com/osm0sis/AnyKernel3` `master` | `41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1` |
| Toolchain | AOSP `prebuilts/clang/host/linux-x86` `clang-r547379` | `70a12c4fe88940ab2b0e6d763492dffa2f07e15a` |
| mkbootimg | AOSP `system/tools/mkbootimg` | `d2bb0af5ba6d3198a3e99529c97eda1be0b5a093` |

- **Clang:** `Android (13174946, +pgo, +bolt, +lto, +mlgo, based on r547379) clang version 20.0.0 (b718bcaf8c198c82f3021447d943401e3ab5bd54)`; **LLD 20.0.0**.
- Flags: `make O=out ARCH=arm64 LLVM=1 LLVM_IAS=1` (lo mismo que pasa el device tree).
  No hace falta GCC: el vDSO de 32 bits también se compila con Clang.
- Reproducibilidad: SHAs fijados en `config/build.env`, `KBUILD_BUILD_TIMESTAMP` = fecha
  del commit base, `KBUILD_BUILD_USER/HOST` constantes. Canal `nightly` = punta de ramas.
  Con ThinLTO el binario puede variar entre entornos distintos; lo garantizado es que
  fuentes + config + toolchain están fijados y el `.config` del binario se publica.

## 3. Reconocimiento del árbol (§5.2 del encargo)

- `Makefile`: `VERSION=4 PATCHLEVEL=14 SUBLEVEL=357 EXTRAVERSION=-openela`.
- Defconfigs: `mojito_defconfig` (el del device tree) y `mojito-stock_defconfig`.
- Ya presentes: `drivers/staging/qcacld-3.0`, `qca-wifi-host-cmn`, `fw-api`,
  `realtek/rtl8xxxu`, `realtek/rtlwifi`, `mediatek/mt7601u`, `zydas`,
  `staging/rtl8188eu`, `rtl8712`, `rtl8723bs`, `net/mac80211`, `net/wireless`,
  `usb/gadget/function/f_hid.c`.
- Ausentes (los añaden parches de Kali): `realtek/rtw88`, `realtek/rtl8812au` (88XXAU).
- **KernelSU/xxKSU: no está en la rama `17.0`** (ni `drivers/kernelsu` ni símbolos `KSU`).
  Root recomendado: **Magisk** (el ZIP conserva su ramdisk).
- Estado de partida de `mojito_defconfig`: `MODULES` off, `MAC80211` off,
  `CFG80211_WEXT` off, `SYSVIPC` off, `BT_RFCOMM`/`BNEP`/`HCIBTUSB`/`HCIVHCI` off,
  `USB_CONFIGFS_{ACM,SERIAL,ECM,RNDIS,EEM}` off, `USB_ACM`/`USB_SERIAL` off, `CAN` off,
  `MEDIA_SDR_SUPPORT` off; ya on: `CFG80211`, `BT`, `BT_HIDP`, `USB_CONFIGFS_F_HID`,
  `USB_CONFIGFS_MASS_STORAGE`, `IKCONFIG(_PROC)`, `LTO_CLANG`, `THINLTO`, `CFI_CLANG`,
  `BUILD_ARM64_APPENDED_DTB_IMAGE`, `LOCALVERSION_AUTO` (se apaga).
- **IKCONFIG trucado:** `kernel/Makefile` incrustaba `arch/arm64/configs/mojito-stock_defconfig`
  (una config 4.14.190 de stock) en lugar del `.config` real, así que `/proc/config.gz`
  no describía el kernel. Se corrige con el parche propio `0006`.
- **DTS de la placa:** no hay ficheros `mojito`/`sunny`: Xiaomi usa
  `arch/arm64/boot/dts/qcom/sm6150-idp-overlay.dts` (msm-id 355, **board-id 34**, panel
  `k7`) sobre `sm6150.dtb`. El build genera `dtb.img` y `dtbo.img`; no se modifica ningún DTS.

### Arranque (de `device_xiaomi_mojito` y `device_xiaomi_sm6150-common`, rama 17.0)

| Parámetro | Valor real | Nota |
|---|---|---|
| Esquema | A/B con *virtual A/B*, `recovery-as-boot` | `IS_SLOT_DEVICE=1` |
| Header de `boot.img` | **3** (2 sin virtual A/B) | El encargo decía 4: el árbol real usa 3 |
| Imagen en `boot` | `Image` **sin comprimir** (`BOARD_KERNEL_IMAGE_NAME`) | |
| DTB | en **`vendor_boot`** (header v3 + `BOARD_INCLUDE_DTB_IN_BOOTIMG`) | No va en `boot` |
| dtbo | partición propia (`BOARD_KERNEL_SEPARATED_DTBO`), 24 MiB | |
| `boot` | 128 MiB | |
| cmdline | `androidboot.hardware=qcom androidboot.usbcontroller=a600000.dwc3 loop.max_part=7 lpm_levels.sleep_disabled=1 service_locator.enable=1 msm_rtb.filter=0x237 androidboot.serialconsole=0 kpti=off kasan=off androidboot.fstab_suffix=qcom` | En header v3 la cmdline viaja en `vendor_boot`; el ZIP no la toca |

## 4. Decisiones (y desviaciones del encargo, justificadas)

1. **Vía A (todo built-in, sin `CONFIG_MODULES`).** Sin firma de módulos ni `.ko` que
   empaquetar; `modules: 0` en `devices.yml`.
2. **El ZIP lleva `Image`, no `Image.gz-dtb`.** Con header v3 el bootloader toma el DTB de
   `vendor_boot` y la ROM espera la imagen sin comprimir; `Image` es lo que hay hoy en el
   `boot` de la ROM. `Image.gz-dtb` se sigue generando y se publica como referencia.
3. **AnyKernel3 con `split_boot`/`flash_boot`:** solo cambia el kernel del slot activo;
   ramdisk (incl. Magisk), DTB, dtbo y cmdline quedan intactos. Sin `dtb`/`dtbo.img` en el
   ZIP, así AK3 no toca `vendor_boot` ni `dtbo`.
4. **CFI estricto por defecto**, con interruptor `cfi_mode=permissive` en el workflow por si
   un driver fuera de árbol provoca un pánico CFI en hardware. LTO/CFI no se desactivan.
5. **Toolchain AOSP Clang r547379** en vez de Neutron/antman: es de Google, se fija por
   commit y es la familia que usan las ROMs para este árbol.
6. **Dos ids en `devices.yml`**: `mojito-los` (Android 17) y `mojito-16` (Android 16), como
   proponía el encargo. Se probó primero un único id con dos `versions`, pero el instalador
   oficial no tiene `--seventeen` y no podría generar el de A17 (§1d).
7. **`boot.img` bajo demanda:** se genera solo a partir del `boot.img` de la ROM del
   usuario (`stock_boot_url` o `work/stock_boot.img`), con `mkbootimg` AOSP en x86_64
   (el `magiskboot` de AnyKernel3 es ARM). `repack_boot.py` verifica que solo cambia el kernel.
8. **Licencia GPL-2.0** (antes el repo tenía MIT), como pide el encargo y exige el kernel.
9. Opciones del fragmento del encargo que **no** se activan: `KALLSYMS_ALL` (exige
   `DEBUG_KERNEL`) y `DVB_ZD1301_DEMOD` (demodulador DVB-T, no hace falta para SDR).
   Añadidas respecto al encargo: `POSIX_MQUEUE`, `MACVLAN`, `RTW88*` USB,
   `88XXAU`, sintonizadores RTL-SDR (`R820T`, `E4000`, `FC0012/13`, `FC2580`).
   `RTW88_8812AU/8821AU/8814AU` se dejan **off** a propósito: esos chips los cubre 88XXAU
   (inyección probada por aircrack-ng).

## 5. Parches

`scripts/smartpatch.py` aplica cada parche; si no aplica limpio, analiza hunk a hunk:
los que ya están en el árbol se omiten, y ante un conflicto real no aplica nada.

| Parche (Kali `patches/4.14`) | Resultado (17.0 y 16.2) |
|---|---|
| `fix-yylloc.dtc-lexer.lex.c_shipped` | **No aplicable/innecesario**: 17.0 no tiene el lexer *shipped* (se genera de `dtc-lexer.l`, ya corregido); en 16.2 el fichero no define `yylloc` |
| `fix-thread_info.h-compile-time-errors` | Aplicado |
| `fix-ath9k-naming-conflict` | Aplicado |
| `add-wifi-injection-4.14` | Aplicado (**obligatorio**) |
| `add-qcacld-3.0-injection-4.14` | Aplicado (**obligatorio**); 1 hunk ya presente omitido (`connect_start(..., 0)` en `join_ibss`) |
| `add-rtl8188eus-to-rtl8xxxu-drivers` | Aplicado con filtro de rebase (`patches/4.14/rebase/…filter`: `} __packed;` de un backport); 12 hunks de cabeceras SPDX ya presentes omitidos. La variante `-4.14` tenía 4 conflictos y no se usa |
| `add-rtl88xxau-5.6.4.2-drivers` | Aplicado |
| `add-rtw88-drivers-4.14` | Aplicado |
| `add-ub500-to-btusb` | Aplicado |

Arreglos propios (`patches/4.14/`, se aplican tras los de Kali):

| Parche | Error que resuelve |
|---|---|
| `0001` rtl8xxxu: quitar `.needs_full_init` de 8192e | `field designator 'needs_full_init' does not refer to any field` (backport de stable vs. rtl8xxxu de upstream del parche Kali) |
| `0002` rtl8812au: usar la macro `fallthrough` | `use of undeclared identifier '__fallthrough__'` (el árbol ya backportea `fallthrough`) |
| `0003` qcacld-3.0: enlazar cabeceras de inyección en `inc/` | `'wlan_hdd_frame_inject.h' file not found` (el árbol aplana los includes de qcacld con symlinks) |
| `0004` rtl8812au: renombrar `rtw_regd_init`/`rtw_sec_write_cam` | `ld.lld: duplicate symbol` con rtw88 al ser ambos built-in |
| `0005` rtl8812au: helpers MAC `static __inline` | `ld.lld: undefined symbol: is_broadcast_mac_addr` (`extern __inline` gnu89 + ThinLTO) |
| `0006` kernel: `/proc/config.gz` con el `.config` real | El árbol incrustaba `mojito-stock_defconfig` (4.14.190) como IKCONFIG: `/proc/config.gz` mentía. Lo detectó `50_verify.sh` (los drivers estaban enlazados pero la config embebida no los listaba) |

## 6. Configuración

`mojito_defconfig` + `config/nethunter_mojito.fragment` + `CONFIG_LOCALVERSION="-NetHunter-mojito"`
→ `merge_config.sh` → `olddefconfig` → `savedefconfig` = `nethunter_mojito_defconfig`
(commit propio en el árbol). Antes de compilar se comprueba cada una de las **145**
opciones pedidas contra el `.config` final: **145/145 OK** en 17.0 y en 16.2.
Los **28 símbolos núcleo** (`config/nethunter_core.list`) detienen el build si alguno no queda `=y`.

## 7. Limitaciones conocidas

- **WiFi interno (qcacld-3.0):** monitor/inyección **parcial o inestable** por naturaleza
  del chip, aun con el parche. Para auditoría seria: **adaptador USB** (AR9271/RTL8812AU).
- **Firmware de adaptadores** (`htc_9271.fw`, Realtek, MT7601U) no va en el kernel: lo
  aporta el paquete NetHunter o se copia a `/vendor/firmware`.
- **CFI + drivers fuera de árbol** (rtl88xxau, rtw88, rtl8188eus): no probados en
  hardware; si alguno provoca un pánico CFI, compilar con `cfi_mode=permissive` y reportar.
- `rtl88xxau` (88XXAU) y `rtw88` conviven built-in; los chips 8812AU/8821AU/8814AU los
  atiende 88XXAU (rtw88 solo 8822BU/8822CU/8821CU/8723DU).
- No verificable sin el teléfono: arranque, HID real, `wlan1`/inyección, BT-Arsenal,
  CAN, SDR, NFS (ver [PRUEBAS.md](PRUEBAS.md)).

## 8. Checklist del encargo (§16 + reproducibilidad EE.5)

Encargo §16:

- [x] Repo con la estructura de §3 y commits limpios (se usa el repo existente
      `devxs614/Kali-nethunter-kernel-xiaomi` en lugar de crear `nethunter-kernel-mojito`).
- [x] `10_fetch_sources.sh` clona kernel (rama `17.0`, SHA fijado y registrado), kernel-builder y AnyKernel3.
- [x] `nethunter_mojito.fragment` escrito y fusionado; `nethunter_mojito_defconfig` generado.
- [x] Parches de Kali aplicados; el omitido, justificado (§5).
- [x] `30_build_kernel.sh` compila sin errores con Clang/LLVM, **LTO + CFI activos**.
- [x] Se generan `Image.gz-dtb`, `Image`, `dtbo.img`, `dtb.img` y `sm6150.dtb`.
- [x] `50_verify.sh` en verde para todos los símbolos núcleo (vía IKCONFIG real).
- [x] `40_package.sh` produce `*-AnyKernel3.zip` y `SHA256SUMS.txt` (+ `boot.img` si se
      aporta el boot de la ROM).
- [x] Workflow de Actions de principio a fin en verde con artefactos (§1c).
- [x] **Release** de GitHub publicada: `build-7` y `build-9` (§1c).
- [x] `devices.yml.fragment` (YAML válido) y estructuras `seventeen/mojito-los/` y
      `sixteen/mojito-16/` en el paquete Kali.
- [x] El instalador oficial de Kali genera el instalador de kernel para ambos ids (§1d).
- [x] `README.md`, `GUIA_DE_FLASHEO.md`, `INFORME.md`, `TROUBLESHOOTING.md` (+ `PRUEBAS.md`) en español.
- [x] Riesgos y ruta de recuperación documentados de forma destacada.
- [x] Créditos y licencias (GPL-2.0, autoría original de cada parche conservada en la serie).

Reproducibilidad (EE.5):

- [x] `kernel_commit.txt` / `sources.txt` con SHA del árbol y versión Linux.
- [x] SHAs de kernel-builder y AnyKernel3 fijados y registrados.
- [x] Versión exacta de Clang en `toolchain_version.txt`.
- [x] `KBUILD_BUILD_TIMESTAMP`/`USER`/`HOST` fijados.
- [x] `.config` del binario (`…-config.txt`) y `SHA256SUMS.txt` publicados con cada build.
- [x] Fuente correspondiente publicada (`…-nethunter-patches.zip` + este repo).
- [x] Las notas de la release enlazan el commit y el run de CI (en la primera release).


## 9. Siguientes pasos

1. **Pruebas en el teléfono** con [PRUEBAS.md](PRUEBAS.md) y reportar resultados.
2. Ajustar `features` en `nethunter-device/devices.yml.fragment` a lo probado y enviar
   el MR a Kali ([README_merge_request.md](nethunter-device/README_merge_request.md)).
3. Mantenimiento: el *nightly* mensual avisa si un cambio upstream rompe un parche; para
   un nuevo *stable*, actualizar los SHAs de `config/build.env` tras un build verde.
