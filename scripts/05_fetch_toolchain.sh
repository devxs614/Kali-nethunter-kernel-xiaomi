#!/usr/bin/env bash
# Fase 0: descarga el AOSP Clang fijado (prebuilts de Google, por commit).
# Mismo compilador que usan las ROMs LineageOS/AOSP para este árbol (LLVM=1 LLVM_IAS=1).
source "$(dirname "$0")/lib.sh"
CLANG_DIR="$TC_DIR/clang-$CLANG_VERSION"
mkdir -p "$TC_DIR"

if [ ! -x "$CLANG_DIR/bin/clang" ]; then
  tmp="$TC_DIR/clang-$CLANG_VERSION.tar.gz"
  download "$CLANG_URL" "$tmp"
  mkdir -p "$CLANG_DIR.partial"
  tar -xzf "$tmp" -C "$CLANG_DIR.partial"
  rm -f "$tmp"
  # Poda de lo que un build de kernel no usa (runtimes NDK/sanitizers, lldb,
  # libs Windows): de ~3,7 GB a ~1,5 GB. Las cabeceras de lib/clang/*/include se conservan.
  ( cd "$CLANG_DIR.partial" && rm -rf runtimes_ndk_cxx android_libc++ musl python3 \
      lib/clang/*/lib lib/liblldb.so* lib/x86_64-w64-windows-gnu bin/lldb* )
  mv "$CLANG_DIR.partial" "$CLANG_DIR"
else
  log "Clang ya presente en $CLANG_DIR"
fi
ln -sfn "clang-$CLANG_VERSION" "$TC_DIR/clang"

export PATH="$TC_DIR/clang/bin:$PATH"
for t in clang ld.lld llvm-ar llvm-nm llvm-objcopy llvm-objdump llvm-strip; do require "$t"; done
{
  echo "AOSP prebuilts/clang/host/linux-x86 @ $CLANG_AOSP_COMMIT (clang-$CLANG_VERSION)"
  clang --version | head -1
  ld.lld --version | head -1
} | tee "$WORK/toolchain_version.txt"
ok "Clang listo"
