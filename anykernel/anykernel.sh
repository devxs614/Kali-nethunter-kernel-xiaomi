### AnyKernel3 Ramdisk Mod Script
## osm0sis @ xda-developers
## Adaptado a Kali NetHunter para Xiaomi Redmi Note 10 (mojito / sunny)

### AnyKernel setup
# global properties
properties() { '
kernel.string=NetHunter Kernel para Redmi Note 10 (mojito/sunny)
do.devicecheck=1
do.modules=0
do.systemless=0
do.cleanup=1
do.cleanuponabort=0
device.name1=mojito
device.name2=sunny
device.name3=mojito_global
device.name4=sunny_global
device.name5=mojito_eea
device.name6=sunny_eea
supported.versions=
supported.patchlevels=
supported.vendorpatchlevels=
'; } # end properties


### AnyKernel install
## boot shell variables
# mojito/sunny: A/B (virtual A/B), boot header v3. El DTB vive en vendor_boot y
# el dtbo en su propia partición: este paquete SOLO sustituye la imagen del kernel
# dentro de boot (ramdisk, cmdline, DTB y dtbo de la ROM quedan intactos).
BLOCK=/dev/block/bootdevice/by-name/boot;
IS_SLOT_DEVICE=1;
RAMDISK_COMPRESSION=auto;
PATCH_VBMETA_FLAG=auto;

# import functions/variables and setup patching - see for reference (DO NOT REMOVE)
. tools/ak3-core.sh;

# boot install
# split_boot/flash_boot: no se desempaqueta ni reempaqueta el ramdisk, así se
# conserva tal cual (incluido el de Magisk si está instalado).
split_boot;
flash_boot;
## end boot install
