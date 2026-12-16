# NetHunter Kernel — Redmi Note 10 (mojito / sunny)

Kernel Android con soporte **Kali NetHunter completo** (*Full NetHunter*) para el
**Xiaomi Redmi Note 10 4G** (`mojito`/`sunny`, modelo `M2101K7AG`, Snapdragon 678 /
SM6150, Linux 4.14), compilado de forma **reproducible en GitHub Actions** y empaquetado
como ZIP AnyKernel3 flasheable.

> **¿Solo quieres instalarlo?** Lee la **[Guía de flasheo](GUIA_DE_FLASHEO.md)**.
> **¿Algo falla?** → [TROUBLESHOOTING.md](TROUBLESHOOTING.md) · **¿Qué probar?** → [PRUEBAS.md](PRUEBAS.md) ·
> **Informe técnico** → [INFORME.md](INFORME.md)

## Estado

| | |
|---|---|
| Kernel base | [`ximi-mojito/android_kernel_xiaomi_mojito`](https://github.com/ximi-mojito/android_kernel_xiaomi_mojito), Linux **4.14.357-openela** |
| Builds | **Android 17** (rama `17.0`) — principal · **Android 16** (rama `16.2`) — extra |
| ROMs | LineageOS 24, PixelOS 17, Infinity-X / Bliss (A17). Para A16 usa el ZIP `a16`. **No MIUI/HyperOS.** |
| Toolchain | AOSP Clang 20 (`clang-r547379`), `LLVM=1 LLVM_IAS=1`, **LTO + CFI activos** |
| Root | Magisk (recomendado). El ZIP conserva el ramdisk de Magisk. |
| Verificación | Estática en CI: config embebida (`/proc/config.gz`) + drivers enlazados. **Falta la prueba en hardware** ([PRUEBAS.md](PRUEBAS.md)). |

### Funciones NetHunter

| Función | Qué la habilita | Estado |
|---|---|---|
| HID / BadUSB / DuckHunter | `USB_CONFIGFS_F_HID` (gadget DWC3) | ✔ en el binario · ⏳ hardware |
| RNDIS / ECM / ACM / mass-storage (DriveDroid) | gadget configfs | ✔ · ⏳ |
| Inyección WiFi con **adaptador USB** | `MAC80211` + parche de inyección Kali + drivers: AR9271 (`ath9k_htc`), RTL8812AU/8821AU/8814AU (aircrack-ng), RTL8188EUS (`rtl8xxxu`), RTW88 (8822BU/8821CU/8822CU/8723DU), RT2800USB, MT7601U, RTL8187, ZD1211, CARL9170 | ✔ · ⏳ |
| Monitor/inyección en el **WiFi interno** | parche qcacld-3.0 de kimocoder/aircrack-ng | ✔ compilado · ⚠️ **parcial por naturaleza** |
| BT-Arsenal | `BT_RFCOMM(+TTY)`, `BNEP`, `HIDP`, `HCIVHCI` (BT interno vía bluebinder), `HCIBTUSB` + parche UB500 | ✔ · ⏳ |
| CARsenal (CAN) | `CAN`, `CAN_RAW/BCM/GW`, `vcan`, `slcan`, gs_usb, PEAK, Kvaser, 8dev, EMS, MCP251x | ✔ · ⏳ |
| SDR | RTL-SDR (`rtl28xxu` + `rtl2832_sdr`, R820T…), HackRF, AirSpy, MSi2500 | ✔ · ⏳ |
| NFS cliente/servidor, USB-serie (CH341/FTDI/CP210x/PL2303), USB-Ethernet | config | ✔ · ⏳ |
| Metasploit con BD | `SYSVIPC` (PostgreSQL) | ✔ · ⏳ |

✔ = verificado en el binario por CI · ⏳ = pendiente de confirmar en el teléfono ·
⚠️ El WiFi interno de los Snapdragon solo da monitor/inyección **parcial o inestable**;
para auditoría seria usa un **adaptador USB** (AR9271 o RTL8812AU).

## Descargar

1. Pestaña **[Releases](../../releases)** (la más reciente: [`releases/latest`](../../releases/latest)) → baja `NetHunter-mojito-a17-<fecha>-<commit>-AnyKernel3.zip`
   (o `a16` si tu ROM es Android 16) y `SHA256SUMS.txt`.
2. Verifica: `sha256sum -c SHA256SUMS.txt --ignore-missing`.
3. Si aún no hay release, cada ejecución de **Actions → Build NetHunter Kernel** deja los
   mismos ficheros como artefactos (30 días).

Cada build publica además:

| Fichero | Para qué |
|---|---|
| `…-AnyKernel3.zip` | **Instalar** (recovery / `adb sideload`). Solo cambia el kernel. |
| `…-boot.img` | Solo si se lanzó con `stock_boot_url`: `fastboot boot`/`flash` |
| `…-kali-nethunter-kernels.zip` | Estructura `seventeen/mojito-los/Image` o `sixteen/mojito-16/Image` + `devices.yml` para el MR a Kali |
| `…-kali-kernel-installer.zip` | El mismo kernel empaquetado por el **instalador oficial de Kali** (`build.py -i`): prueba de que el MR funciona; alternativa al ZIP AnyKernel3 que además añade firmware de adaptadores USB |
| `…-nethunter-patches.zip` | Fuente correspondiente (GPL): serie de parches sobre el commit base |
| `…-config.txt` | `.config` extraído **del propio binario** |
| `…-Image.gz-dtb`, `…-dtbo.img` | Referencia (no hacen falta para instalar) |

## Compilarlo tú (un clic)

**Actions → Build NetHunter Kernel (mojito/sunny) → Run workflow**:

| Entrada | Valores |
|---|---|
| `channel` | `stable` (commits fijados en `config/build.env`, reproducible) · `nightly` (punta de las ramas) |
| `cfi_mode` | `strict` (por defecto) · `permissive` (solo si un adaptador USB provoca reinicios por CFI) |
| `stock_boot_url` | (opcional) enlace directo al `boot.img` de tu ROM A17 → genera también un `boot.img` NetHunter |
| `release` | publicar release |

Un `push` a `config/`, `scripts/`, `patches/`, `anykernel/` o al workflow también compila;
un cron mensual hace un *nightly* (pre-release) con los últimos parches de seguridad.

En local (Ubuntu 22.04/24.04, ~25 GB libres):
```bash
bash scripts/00_setup_env.sh      # dependencias (apt)
bash scripts/05_fetch_toolchain.sh
bash scripts/10_fetch_sources.sh  # kernel + kali-nethunter-kernel-builder + AnyKernel3 (fijados)
bash scripts/20_apply_nethunter.sh
bash scripts/30_build_kernel.sh
bash scripts/50_verify.sh
bash scripts/60_kali_installer.sh # (opcional) valida el paquete con el instalador oficial de Kali
bash scripts/40_package.sh        # -> prebuilt/
```

## Cómo está hecho

```
config/build.env                  fuentes, commits y toolchain fijados
config/nethunter_mojito.fragment  opciones NetHunter (se fusionan con mojito_defconfig)
config/nethunter_core.list        símbolos obligatorios (se comprueban antes y después de compilar)
scripts/10_fetch_sources.sh       clona las 3 fuentes en commits fijados
scripts/20_apply_nethunter.sh     parches de Kali (+ propios) y merge_config -> nethunter_mojito_defconfig
scripts/smartpatch.py             aplica parches omitiendo hunks ya presentes; rechaza conflictos reales
scripts/30_build_kernel.sh        Clang/LLVM, LTO+CFI, Image + DTB/DTBO
scripts/50_verify.sh              IKCONFIG del binario + símbolos de cada driver/parche
scripts/40_package.sh             ZIP AnyKernel3, paquete Kali, serie de parches, boot.img opcional
scripts/60_kali_installer.sh      valida el paquete del MR con el instalador oficial de Kali (build.py -i)
scripts/repack_boot.py            boot.img = boot de tu ROM con SOLO el kernel cambiado
patches/4.14/                     arreglos propios para este árbol (+ rebase/ filtros de contexto)
anykernel/anykernel.sh            AnyKernel3 para mojito/sunny (A/B, solo kernel)
nethunter-device/                 entrada devices.yml + cómo enviar el MR a Kali
```

Los parches de Kali **no se copian**: se descargan de su repo en un commit fijado y se
aplican; este repo solo guarda los arreglos necesarios para el árbol 4.14.357 (ver
[INFORME.md](INFORME.md)).

## ⚠️ Avisos

Desbloquear el bootloader y flashear **borra todos los datos** y **anula la garantía**.
Un kernel puede no arrancar: **guarda el `boot.img` de tu ROM** antes y ten `fastboot`
a mano (`fastboot flash boot boot_rom.img` te devuelve a un sistema que arranca).
**No re-bloquees el bootloader** con este kernel.

## Uso responsable

Kali NetHunter es una plataforma de **seguridad defensiva y pentest autorizado**. Usa la
captura/inyección WiFi, HID/BadUSB, Bluetooth, CAN o SDR solo sobre redes y equipos
**propios** o con **autorización explícita y por escrito**. Interceptar tráfico, inyectar
paquetes o acceder a sistemas ajenos sin permiso es ilegal en la mayoría de países
(incluido Ecuador).

## Créditos y licencia

**GPL-2.0** (como el kernel Linux; ver [LICENSE](LICENSE)). Cada parche conserva su autoría.

- Kernel base: **backslashxx / ximi-mojito** (y Xiaomi / Qualcomm CAF / OpenELA).
- Parches y kernel-builder: **Kali NetHunter** (Re4son, yesimxev y equipo).
- Inyección qcacld-3.0 y drivers Realtek: **kimocoder / aircrack-ng** (y Loukious, Cyber Knight).
- Empaquetado: **AnyKernel3** de **osm0sis**.
- Toolchain: **AOSP Clang** (Google).
