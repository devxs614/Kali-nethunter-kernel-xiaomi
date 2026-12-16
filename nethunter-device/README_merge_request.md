# Cómo enviar el Redmi Note 10 (mojito/sunny) a Kali NetHunter

El dispositivo **no está** en el `devices.yml` oficial (comprobado en diciembre de 2026),
así que esto añade un dispositivo nuevo a
[`kali-nethunter-kernels`](https://gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-kernels).

## 0. Antes de enviar nada

- Haz las pruebas de [`PRUEBAS.md`](../PRUEBAS.md) en el teléfono.
- **Recorta `features`** en `devices.yml.fragment` a lo que haya pasado su prueba en
  hardware. Ahora mismo la lista refleja lo verificado **estáticamente** (config embebida +
  drivers enlazados); un feature declarado que no funciona es peor que no declararlo.
- Ajusta `version` si publicas una nueva versión.

## 1. Lo que ya prepara el CI

Cada release incluye `NetHunter-mojito-<a17|a16>-…-kali-nethunter-kernels.zip`, con la
estructura exacta que espera el repo de Kali:

```
seventeen/mojito-los/Image          # kernel Android 17 (rama 17.0), del ZIP a17
sixteen/mojito-16/Image             # kernel Android 16 (rama 16.2), del ZIP a16
devices.yml.fragment                # entrada a añadir en devices.yml
```

**Dos ids de kernel** (`mojito-los` para Android 17 y `mojito-16` para Android 16), como
`surya-16`/`surya-los`: el instalador oficial actual **no tiene `--seventeen`** (llega hasta
`--sixteen`) y solo autoselecciona la versión cuando el id está en **una única** carpeta de
versión. Con un solo id en `seventeen/` y `sixteen/` a la vez, el de Android 17 no se
podría generar.

Cada build comprueba además el paquete con el **instalador oficial de Kali**
(`scripts/60_kali_installer.sh`, commits fijados en `config/build.env`): inserta la entrada en
el `devices.yml` oficial, ejecuta `build.py -i` y verifica que el ZIP lleva nuestra `Image`
y nuestros `device.name`. Ese ZIP se publica como `…-kali-kernel-installer.zip`.

Se usa `Image` (ARMv8, sin comprimir), uno de los nombres que admite el instalador: en
mojito/sunny el boot es *header v3*, el DTB vive en `vendor_boot` y la ROM espera la imagen
sin comprimir, así que **no** hace falta `dtb.img` ni `Image.gz-dtb`. `modules: 0` porque
todo va *built-in*.

## 2. Pasos

1. Haz *fork* de `gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-kernels`.
2. Copia `seventeen/mojito-los/Image` (ZIP `a17`) y `sixteen/mojito-16/Image` (ZIP `a16`).
3. Añade la entrada de `devices.yml.fragment` a `devices.yml` en su sitio **alfabético**
   (justo después de `- mocha:` y antes de `- nx563j:`), respetando la indentación.
4. **Valida que se genera un instalador** (lo exige la guía "Adding your device"):
   ```bash
   git clone https://gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-installer
   cd kali-nethunter-installer
   ./bootstrap.sh                 # clona kernels/ (apúntalo a tu fork)
   python3 build.py -i -k mojito-los             # Android 17: se autoselecciona (no hay --seventeen)
   python3 build.py -i -k mojito-16 --sixteen    # Android 16
   python3 build.py -k mojito-los -fs full       # instalador completo con rootfs (descarga ~2 GB)
   ```
   Resultado verificado el 16-dic-2026 con el instalador @ `07426bc` y `devices.yml` @
   `820d5c1`: se generan `kernel-nethunter-…-mojito-los-seventeen.zip` y
   `kernel-nethunter-…-mojito-16-sixteen.zip`, cada uno con nuestra `Image` (idéntica byte a
   byte), `device.name1=mojito`, `device.name2=sunny`, `do.modules=0` y 181 ficheros de
   firmware para adaptadores USB.

   Nota sobre las claves: el instalador actual detecta solo la partición `boot` del slot
   activo (`androidboot.slot_suffix` → `boot_a`/`boot_b`), así que `block` y `slot_device` no
   le hacen falta (se dejan porque el README de Kali los sigue documentando). **No** añadas
   `boot_partition`: en un A/B como mojito no existe `by-name/boot` sin sufijo.
5. Commit + push al fork y abre el *merge request* describiendo: dispositivo (`M2101K7AG`,
   `mojito`/`sunny`), ROMs probadas, features **probadas en hardware**, y enlaza este repo
   (fuentes, parches, workflow reproducible y logs del CI). Toma como modelo los MR
   recientes de `surya-16` o `vayu-los`.

## 3. Licencia y créditos

El binario es GPL-2.0. La fuente correspondiente es: árbol `ximi-mojito` en el commit
indicado + la serie de parches (`…-nethunter-patches.zip` en cada release) + este repo.
Créditos: backslashxx / ximi-mojito (kernel base), Kali NetHunter (kernel-builder y
parches), kimocoder / aircrack-ng (inyección qcacld y drivers Realtek), osm0sis (AnyKernel3).
