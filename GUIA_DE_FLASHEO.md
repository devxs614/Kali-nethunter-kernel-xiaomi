# Guía de flasheo — Kernel NetHunter para Redmi Note 10 (mojito / sunny)

Esta guía es para **tu teléfono**: Redmi Note 10 4G, modelo `M2101K7AG` (`sunny_eea`),
Snapdragon 678. **No** sirve para el Note 10 Pro (`sweet`), 10S (`rosemary`), 10 5G
(`camellia`) ni 10 Lite (`miatoll`): ese kernel no arrancaría en esos equipos y el ZIP
se niega a instalarse en ellos.

---

> ## ⚠️ LEE ESTO ANTES DE EMPEZAR
>
> - **Se borrarán todos tus datos.** Desbloquear el bootloader y cambiar de ROM formatea
>   el teléfono. Haz copia de seguridad de fotos, chats (WhatsApp → copia en Drive),
>   contactos y 2FA **antes**.
> - **Pierdes la garantía** al desbloquear y flashear.
> - **Riesgo de bootloop.** Un kernel puede no arrancar. Por eso, antes de instalarlo,
>   **guarda el `boot.img` de tu ROM** (paso 4.1): con él vuelves a un teléfono que
>   arranca en 1 minuto con `fastboot flash boot`.
> - **NUNCA vuelvas a bloquear el bootloader** con este kernel (ni con una ROM no
>   oficial de Xiaomi). Un teléfono bloqueado con software no-stock puede quedar
>   inutilizable. Déjalo desbloqueado para siempre.
> - **Uso legal.** NetHunter es para auditar **tus** redes y equipos o aquellos para los
>   que tengas **permiso escrito**. Atacar redes o dispositivos ajenos es delito
>   (también en Ecuador). Ver [PRUEBAS.md](PRUEBAS.md) para montar un laboratorio propio.

---

## 0. Resumen rápido (los 6 pasos)

1. **Copia de seguridad** de todo (se borrará).
2. **Desbloquea el bootloader** con Mi Unlock (misma cuenta Mi que ya usaste). Déjalo desbloqueado.
3. **Instala una ROM AOSP**: **LineageOS 24** o **PixelOS 17** (Android 17), con su firmware correcto.
4. **Instala Magisk** (root).
5. **Instala el kernel NetHunter**: el ZIP AnyKernel3 de este repo (o el `boot.img`).
6. **Instala NetHunter** (módulo/instalador + app) y descarga el chroot de Kali.

**Botón de pánico:** `fastboot flash boot boot_de_tu_rom.img` → vuelves a un sistema que arranca.

### Qué comprar (opcional, pero muy recomendable para WiFi)

- **Adaptador WiFi USB para auditoría:** empieza con un **Atheros AR9271** (TP-Link
  TL-WN722N **v1**; ojo, la v2/v3 son Realtek). Para 5 GHz: **Alfa AWUS036ACH (RTL8812AU)**.
  El WiFi interno del teléfono solo da modo monitor/inyección **parcial** (ver más abajo).
- **Adaptador OTG USB-C → USB-A hembra.** Mejor con carga *passthrough* (cable en Y) si vas
  a trabajar mucho rato: algunos adaptadores consumen bastante batería.
- Opcional según lo que quieras probar: dongle Bluetooth CSR8510 o TP-Link UB500,
  RTL-SDR (RTL2832U + R820T2), adaptador USB-CAN (CANable/gs_usb), conversor USB-serie.

---

## 1. Preparación en el PC

1. Instala **Android SDK Platform-Tools** (`adb` y `fastboot`) desde la web oficial de
   Android Developers y añádelos al PATH. En Windows instala también los **drivers USB
   de Xiaomi** (o los de Google).
2. Comprueba que funcionan:
   ```bash
   adb version
   fastboot --version
   ```
3. En el teléfono: *Ajustes → Sobre el teléfono → toca 7 veces "Versión de MIUI"*.
   Luego *Ajustes adicionales → Opciones de desarrollador* → activa **Depuración USB**
   y **Desbloqueo OEM**, y en **Estado de Mi Unlock** vincula tu cuenta Mi.

## 2. Desbloquear el bootloader

> Borra todo el teléfono. Haz la copia de seguridad antes.

1. Apaga el teléfono y entra en **fastboot**: mantén **Volumen − + Encendido**.
2. Conéctalo al PC y abre **Mi Unlock** (herramienta oficial de Xiaomi, Windows).
   Inicia sesión con **la misma cuenta Mi** con la que ya desbloqueaste antes: en ese
   caso normalmente no hay espera de 7 días (168 h). Si te pide esperar, espera; no
   hay atajos seguros.
3. Pulsa **Unlock**. El teléfono se reinicia formateado y con el bootloader desbloqueado.
4. Comprueba:
   ```bash
   fastboot oem device-info      # "Device unlocked: true"
   ```

## 3. Instalar la ROM AOSP (Android 17) + Magisk

Este kernel está hecho para ROMs **AOSP** de la familia `ximi-mojito`/LineageOS,
**no para MIUI/HyperOS**. Recomendadas (Android 17):

| ROM | Por qué |
|---|---|
| **LineageOS 24** (ximi-mojito) | Base limpia y la **misma familia** que el kernel de este repo |
| **PixelOS 17** | Incluye Google Apps; cómoda para el día a día |
| Project Infinity-X / BlissRoms (A17) | Alternativas válidas de la misma generación |

Si te quedas en una ROM **Android 16**, usa el ZIP marcado **`a16`** de la release.
**No mezcles** kernel de A17 con ROM de A16 ni al revés.

1. **Firmware:** cada ROM indica qué firmware de Xiaomi necesita (para mojito/sunny suele
   ser el global/EEA `V14.0.9.0`). Tú tienes la variante **EEA** (`sunny_eea`): usa el
   firmware EEA/global que diga la guía de tu ROM. Flashear la ROM sin el firmware
   correcto rompe WiFi, cámara o el arranque.
2. **Sigue la guía de instalación de tu ROM** (normalmente: flashear su `recovery`/`boot`
   por fastboot, arrancar en ese recovery, *Factory reset* y `adb sideload rom.zip`).
3. Arranca Android una vez y comprueba que **todo funciona**: llamadas, datos móviles,
   WiFi, Bluetooth, cámara. Si algo falla ya aquí, es de la ROM/firmware, no del kernel.
4. Instala **Magisk** (APK oficial de su GitHub): la ROM-recovery permite
   `adb sideload Magisk.apk` (renombrado a `.zip` si te lo pide), o parchea el `boot.img`
   con la app Magisk y flashéalo con `fastboot flash boot magisk_patched.img`.

## 4. Instalar el kernel NetHunter

### 4.1. Antes de nada: guarda el `boot.img` de tu ROM (tu red de seguridad)

Saca el `boot.img` del ZIP de la ROM que instalaste: dentro hay un `payload.bin`;
extráelo con **payload-dumper-go** (multiplataforma):
```bash
payload-dumper-go -p boot ROM.zip        # genera extracted_*/boot.img
```
Guárdalo como `boot_rom.img` en el PC **y** en la nube. Con él siempre puedes volver.

### 4.2. Descarga y verifica

En la pestaña **Releases** del repo descarga, para Android 17:

- `NetHunter-mojito-a17-<fecha>-<commit>-AnyKernel3.zip`
- `SHA256SUMS.txt`

Verifica la suma antes de flashear:
```bash
sha256sum -c SHA256SUMS.txt --ignore-missing          # Linux/macOS
certutil -hashfile NetHunter-mojito-a17-...-AnyKernel3.zip SHA256   # Windows: compara a mano
```

### 4.3. (Muy recomendado) Prueba primero SIN instalar: `fastboot boot`

Puedes arrancar el kernel **una sola vez, desde RAM**, sin escribir nada en el
teléfono. Si algo va mal, reinicias y vuelves a tu sistema intacto. Necesita un
`boot.img` con el kernel NetHunter dentro, que se hace **a partir de tu `boot_rom.img`**
(así conserva exactamente el ramdisk y la configuración de tu ROM):

- **Opción A — en GitHub (sin instalar nada):** sube tu `boot_rom.img` a algún sitio con
  enlace directo (p. ej. un *release* de un repo tuyo), ve a **Actions → Build NetHunter
  Kernel → Run workflow** y pega el enlace en `stock_boot_url`. La release incluirá
  `NetHunter-mojito-a17-...-boot.img`.
- **Opción B — en tu PC (Windows/macOS/Linux, solo Python 3):**
  ```bash
  git clone https://github.com/devxs614/Kali-nethunter-kernel-xiaomi
  git clone https://android.googlesource.com/platform/system/tools/mkbootimg
  unzip NetHunter-mojito-a17-...-AnyKernel3.zip Image
  python3 Kali-nethunter-kernel-xiaomi/scripts/repack_boot.py --mkbootimg-dir mkbootimg \
      --stock boot_rom.img --kernel Image --out nethunter_boot.img
  ```
  El script comprueba que **solo** cambia el kernel (cabecera, ramdisk y cmdline idénticos).

> Si ya instalaste Magisk parcheando el boot, usa como base el **`magisk_patched.img`**
> para no perder el root en la prueba.

Arranque temporal:
```bash
adb reboot bootloader
fastboot boot nethunter_boot.img        # NO escribe nada: arranca una vez
```
- **Arranca y todo va** (llamadas, WiFi, y las pruebas de [PRUEBAS.md](PRUEBAS.md)) → instálalo (4.4).
- **No arranca o algo falla** → mantén pulsado Encendido para reiniciar: vuelves a tu
  sistema de antes. Repórtalo (ver [TROUBLESHOOTING.md](TROUBLESHOOTING.md)).
- Si tu bootloader responde que `fastboot boot` no está soportado, sáltate este paso
  (el 4.4 opción A es igual de reversible con tu `boot_rom.img`).

### 4.4. Instalación permanente (elige una)

**Opción A — ZIP AnyKernel3 (recomendada).** Cambia solo el kernel del `boot` del slot
activo y **conserva** tu ramdisk (incluido Magisk), el DTB y el dtbo de la ROM.
```bash
adb reboot recovery
# En el recovery: "Apply update" -> "Apply from ADB"
adb sideload NetHunter-mojito-a17-...-AnyKernel3.zip
# Si avisa de "Signature verification failed", elige "Yes / Install anyway".
```
Con TWRP/OrangeFox: copia el ZIP al teléfono e *Install*. Luego **Reboot system**.

**Opción B — `boot.img` por fastboot** (si generaste `nethunter_boot.img` en 4.3):
```bash
adb reboot bootloader
fastboot flash boot nethunter_boot.img   # escribe en el slot activo
fastboot reboot
```

**Opción C — instalador de kernel de Kali** (`…-kali-kernel-installer.zip`). Es el mismo
kernel empaquetado por el instalador oficial de Kali NetHunter: además del kernel parchea el
ramdisk como hace NetHunter y añade firmware de adaptadores USB. Se flashea igual que la
opción A. La opción A es la más conservadora y la recomendada para la primera vez; la C aún
no se ha probado en un mojito real.

**Volver atrás (en cualquier momento):**
```bash
adb reboot bootloader        # o Volumen − + Encendido con el teléfono apagado
fastboot flash boot boot_rom.img
fastboot reboot
```

### 4.5. Comprueba que corre tu kernel

```bash
adb shell uname -r      # debe terminar en "-NetHunter-mojito"
```
También en *Ajustes → Acerca del teléfono → Versión del kernel*.

## 5. Completar NetHunter

1. Descarga el **NetHunter genérico ARM64** desde la web oficial de Kali NetHunter
   (instalador *full* o el módulo para Magisk) e instálalo según indique Kali (como
   módulo desde la app Magisk o desde recovery). El kernel ya aporta las capacidades;
   ese paquete aporta las apps y el chroot.
2. Abre la app **NetHunter** → concede root → **Kali Chroot Manager** → instala o
   actualiza el chroot **full**.
3. Instala/abre **NetHunter Terminal**, **NetHunter KeX** si quieres escritorio, y
   configura los servicios (SSH, etc.).
4. Haz las pruebas de [PRUEBAS.md](PRUEBAS.md) y **anota qué funciona**: con eso se
   decide qué *features* se declaran al enviar el dispositivo a Kali.

### Firmware de los adaptadores USB

Los drivers van dentro del kernel, pero algunos chips necesitan su **firmware**
(p. ej. `htc_9271.fw` del AR9271, `rtlwifi/*.bin` de Realtek, `mt7601u.bin`). El
paquete de NetHunter instala el firmware habitual en `/system/etc/firmware`. Si al
conectar un adaptador `dmesg` dice `Direct firmware load ... failed`, copia ese fichero
(del paquete `firmware-misc-nonfree` / `firmware-atheros` / `firmware-realtek` de Kali)
a `/vendor/firmware` o `/system/etc/firmware` con root y reconecta.

## 6. Si no tienes PC

- La **compilación** no necesita PC: la hace GitHub Actions y descargas el ZIP con el
  navegador del móvil.
- El **primer** desbloqueo del bootloader y la primera instalación de ROM **sí** necesitan
  PC (fastboot). Es también tu red de seguridad, así que tenlo a mano la primera vez.
- Para **actualizar** el kernel más adelante basta el recovery: copia el ZIP al teléfono
  y flashéalo desde TWRP/OrangeFox, o `adb sideload` desde otro dispositivo con OTG.

## 7. Qué NO hacer

- No re-bloquear el bootloader con este kernel o una ROM no oficial.
- No mezclar kernel `a17` con ROM Android 16 (ni `a16` con Android 17).
- No flashear en MIUI/HyperOS: el kernel es para ROMs AOSP.
- No usar las capacidades de NetHunter contra redes o equipos ajenos sin permiso.
