# Pruebas en el teléfono (Testing Checklist)

La verificación del CI es **estática**: comprueba que el binario lleva cada opción
(`/proc/config.gz` embebido) y que los drivers están enlazados. Lo que sigue solo se
puede comprobar **con el teléfono** y es lo que decide qué *features* se declaran a Kali.

> Haz todas las pruebas en **tu propio laboratorio** (sección final): tus redes, tus
> equipos, tus dispositivos. Probar contra terceros sin permiso escrito es ilegal.

Apunta el resultado de cada prueba (✅ / ⚠️ parcial / ❌) y compártelo en una
incidencia del repo: con eso se actualiza `nethunter-device/devices.yml.fragment`.

| # | Prueba | Resultado |
|---|---|---|
| 1 | El teléfono arranca con el kernel nuevo | |
| 2 | Llamadas, datos, WiFi, BT, cámara y audio siguen funcionando | |
| 3 | `uname -r` termina en `-NetHunter-mojito` | |
| 4 | Apps NetHunter, Terminal y KeX abren | |
| 5 | HID Keyboard / DuckHunter escribe en un PC | |
| 6 | Metasploit con base de datos (`msfconsole`, `db_status`) | |
| 7 | SET (Social Engineering Toolkit) arranca | |
| 8 | Adaptador WiFi USB: `wlan1` + monitor + `aireplay-ng --test` | |
| 9 | WiFi interno (qcacld): entra en monitor / inyecta | |
| 10 | BT-Arsenal: `hciconfig` + escaneo (interno y/o dongle) | |
| 11 | CAN (CARsenal) con adaptador gs_usb o `vcan` | |
| 12 | SDR (RTL-SDR `rtl_test`, HackRF `hackrf_info`) | |
| 13 | NFS (montar un recurso de tu PC) | |
| 14 | USB-serie (`/dev/ttyUSB0` / `ttyACM0`) | |
| 15 | DriveDroid / mass-storage: el PC ve el disco | |
| 16 | kalimenu funciona | |

## 1-3. Confirmar que corre tu kernel

```bash
adb shell uname -a                       # ...-NetHunter-mojito ...
adb shell su -c 'zcat /proc/config.gz | grep -E "CONFIG_(MAC80211|USB_CONFIGFS_F_HID|BT_RFCOMM|BT_HCIVHCI|NFS_FS|CAN|SYSVIPC)="'
```

## 5. HID / BadUSB

- App NetHunter → **HID Attacks** / **DuckHunter**: carga una payload inofensiva (abrir el
  Bloc de notas y escribir "test"), conecta el teléfono por USB a **tu** PC y ejecútala.
- Bajo nivel, con el gadget HID activo:
  ```bash
  adb shell su -c 'ls -l /dev/hidg*'     # deben existir hidg0 (teclado) e hidg1 (ratón)
  ```

## 6-7. Metasploit y SET (terminal Kali)

```bash
service postgresql start && msfdb init
msfconsole -q -x 'db_status; exit'       # "Connected to msf"
setoolkit                                 # debe abrir el menú
```
PostgreSQL necesita `CONFIG_SYSVIPC=y`, que este kernel activa.

## 8. WiFi externo (adaptador por OTG)

```bash
iw dev                         # ¿aparece wlan1?
airmon-ng start wlan1          # crea wlan1mon
airodump-ng wlan1mon           # ¿ves TUS redes?
aireplay-ng --test wlan1mon    # "Injection is working!" = OK
```
Si pasa, se declaran `Injection` + el chip (`ATH9K_HTC`, `RTL88XXAU`, `RTL8188EUS`, `RTW88`…).

## 9. WiFi interno (qcacld-3.0)

```bash
iw dev                         # wlan0 es el interno
airmon-ng start wlan0          # puede fallar o ser inestable
```
Si no entra en monitor o es inestable, **no** se declara `QCACLD`. Es una limitación
conocida del chip, no un fallo del kernel.

## 10. Bluetooth (BT-Arsenal)

```bash
hciconfig -a                   # hci0 = interno (vía bluebinder/VHCI), hci1 = dongle
hciconfig hci0 up
hcitool scan                   # ¿ve TUS dispositivos?
```
Escaneo OK → `BT_RFCOMM` + `Internal_BT` (y `RTL-BT` si funciona un dongle UB500).

## 11. CAN (CARsenal)

Sin hardware, con el bus virtual:
```bash
ip link add dev vcan0 type vcan && ip link set up vcan0
candump vcan0 &  cansend vcan0 123#DEADBEEF      # debe verse la trama
```
Con un adaptador gs_usb (CANable): `ip link set can0 type can bitrate 500000 && ip link set up can0 && candump can0`.

## 12. SDR

```bash
rtl_test        # RTL-SDR: detecta el dongle y lee muestras
hackrf_info     # HackRF One
```

## 13. NFS

```bash
mount -t nfs <IP-de-tu-PC>:/ruta /mnt && ls /mnt
```

## 14. USB-serie

```bash
dmesg | grep -i -E 'ttyUSB|ttyACM'     # al conectar el adaptador/Arduino/Proxmark
```

## 15. Mass storage / DriveDroid

En DriveDroid monta una ISO y conecta el teléfono a tu PC: debe ver un disco USB arrancable.

---

## Laboratorio propio (para probar dentro de la ley)

- **WiFi:** un router viejo **tuyo** (o el punto de acceso de otro móvil tuyo) con WPA2 y
  una clave que conoces. Captura el *handshake* de **tu** red y rómpelo offline. EvilTwin:
  levanta un AP de prueba y conéctate con otro dispositivo tuyo.
- **HID:** tu PC o una máquina virtual con una payload inocua.
- **Bluetooth:** tus propios dispositivos; no interfieras con los ajenos.
- **CAN:** `vcan` (arriba), una placa con dos transceptores, o tu propio vehículo con
  extrema precaución. Nunca el coche de otra persona.
- **SDR:** recepción pasiva (radio FM, ADS-B de aviones) es legal; **transmitir** con
  HackRF requiere licencia y bandas permitidas.
- **NFS / RNDIS / pivoting:** entre tu teléfono y tu PC, en tu LAN.
