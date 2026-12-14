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
seventeen/mojito-los/Image          # kernel Android 17 (rama 17.0)
sixteen/mojito-los/Image            # kernel Android 16 (rama 16.2), del ZIP a16
devices.yml.fragment                # entrada a añadir en devices.yml
```

Se usa `Image` (ARMv8, sin comprimir), uno de los nombres que admite el instalador: en
mojito/sunny el boot es *header v3*, el DTB vive en `vendor_boot` y la ROM espera la imagen
sin comprimir, así que **no** hace falta `dtb.img` ni `Image.gz-dtb`. `modules: 0` porque
todo va *built-in*.

## 2. Pasos

1. Haz *fork* de `gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-kernels`.
2. Copia `seventeen/mojito-los/Image` y `sixteen/mojito-los/Image` de los ZIP de la release.
3. Añade la entrada de `devices.yml.fragment` a `devices.yml` en su sitio **alfabético**
   (entre las entradas que empiezan por `m`), respetando la indentación del fichero.
4. **Valida que se genera un instalador** (lo exige la guía "Adding your device"):
   ```bash
   git clone https://gitlab.com/kalilinux/nethunter/build-scripts/kali-nethunter-installer
   cd kali-nethunter-installer
   ./bootstrap.sh                 # clona kernels/ (apúntalo a tu fork)
   python3 build.py -k mojito-los --seventeen -fs full     # o -i para solo kernel
   python3 build.py -k mojito-los --sixteen  -i
   ```
   Si tu versión del instalador aún no acepta `--seventeen`, prueba con la más cercana
   que admita o abre una incidencia en el instalador.
5. Commit + push al fork y abre el *merge request* describiendo: dispositivo (`M2101K7AG`,
   `mojito`/`sunny`), ROMs probadas, features **probadas en hardware**, y enlaza este repo
   (fuentes, parches, workflow reproducible y logs del CI). Toma como modelo los MR
   recientes de `surya-16` o `vayu-los`.

## 3. Licencia y créditos

El binario es GPL-2.0. La fuente correspondiente es: árbol `ximi-mojito` en el commit
indicado + la serie de parches (`…-nethunter-patches.zip` en cada release) + este repo.
Créditos: backslashxx / ximi-mojito (kernel base), Kali NetHunter (kernel-builder y
parches), kimocoder / aircrack-ng (inyección qcacld y drivers Realtek), osm0sis (AnyKernel3).
