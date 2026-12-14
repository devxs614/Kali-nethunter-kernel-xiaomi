#!/usr/bin/env python3
"""Sustituye SOLO el kernel de un boot.img (header v0-v4) con las herramientas AOSP.

  1. unpack_bootimg.py --format=mkbootimg  -> argumentos exactos del boot stock
     (header_version, cmdline, os_version/patch_level, ramdisk, dtb...).
  2. mkbootimg.py con esos mismos argumentos, cambiando únicamente --kernel.
  3. Verificación: se desempaqueta el resultado y se compara con el stock.
     Todo (cabecera, cmdline, ramdisk, dtb) debe ser idéntico salvo el kernel,
     que debe coincidir byte a byte con la imagen compilada.

Uso: repack_boot.py --mkbootimg-dir DIR --stock boot.img --kernel Image --out new.img
                    [--report fichero] [--max-size 134217728]
"""
import argparse
import filecmp
import hashlib
import os
import shlex
import subprocess
import sys
import tempfile


def run(cmd):
    r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    if r.returncode != 0:
        sys.exit(f"Error ejecutando {' '.join(cmd)}:\n{r.stderr}")
    return r.stdout


def unpack(tools, img, outdir):
    """Devuelve (lista de argumentos mkbootimg, texto info)."""
    args = run([sys.executable, os.path.join(tools, "unpack_bootimg.py"),
                "--boot_img", img, "--out", outdir, "--format=mkbootimg", "-0"])
    info = run([sys.executable, os.path.join(tools, "unpack_bootimg.py"),
                "--boot_img", img, "--out", outdir + "-info"])
    parts = args.split("\0")
    if parts and parts[-1] == "":
        parts.pop()          # solo el separador final; los vacíos intermedios (--board '') cuentan
    return parts, info


def sha(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--mkbootimg-dir", required=True)
    ap.add_argument("--stock", required=True)
    ap.add_argument("--kernel", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--report")
    ap.add_argument("--max-size", type=int, default=134217728)  # partición boot de mojito
    a = ap.parse_args()
    tools = a.mkbootimg_dir

    with tempfile.TemporaryDirectory() as tmp:
        stock_dir = os.path.join(tmp, "stock")
        args, stock_info = unpack(tools, a.stock, stock_dir)
        if "--kernel" not in args:
            sys.exit("El boot stock no contiene kernel (¿es un init_boot/vendor_boot?)")
        i = args.index("--kernel")
        args[i + 1] = os.path.abspath(a.kernel)
        run([sys.executable, os.path.join(tools, "mkbootimg.py"), *args, "--output", a.out])

        new_dir = os.path.join(tmp, "new")
        new_args, new_info = unpack(tools, a.out, new_dir)

        # Comparación: todo igual salvo el kernel.
        def norm(lst, d):
            return [x.replace(d, "<DIR>") for x in lst]
        sa, na = norm(args, stock_dir), norm(new_args, new_dir)
        sa[i + 1] = na[na.index("--kernel") + 1] = "<KERNEL>"
        problems = []
        if sa != na:
            problems.append(f"argumentos distintos:\n  stock: {sa}\n  nuevo: {na}")
        for name in sorted(os.listdir(stock_dir)):
            if name == "kernel":
                continue
            p1, p2 = os.path.join(stock_dir, name), os.path.join(new_dir, name)
            if os.path.isfile(p1) and not (os.path.isfile(p2) and filecmp.cmp(p1, p2, shallow=False)):
                problems.append(f"{name} difiere del stock")
        if not filecmp.cmp(os.path.join(new_dir, "kernel"), a.kernel, shallow=False):
            problems.append("el kernel del boot.img nuevo no coincide con la imagen compilada")
        size = os.path.getsize(a.out)
        if size > a.max_size:
            problems.append(f"boot.img ({size} B) excede la partición ({a.max_size} B)")

        hv = next((ln for ln in new_info.splitlines() if "header version" in ln), "?")
        cmd = next((ln for ln in new_info.splitlines() if ln.startswith("command line args")), "")
        report = [
            f"stock:   {a.stock} (sha256 {sha(a.stock)})",
            f"nuevo:   {a.out} (sha256 {sha(a.out)}, {size} B)",
            f"cabecera: {hv.strip()}",
            f"cmdline:  {cmd.split(':', 1)[-1].strip() or '(vacía en boot; en v3+ va en vendor_boot)'}",
            "mkbootimg: " + " ".join(shlex.quote(x) for x in na),
            "resultado: " + ("OK, solo cambia el kernel" if not problems else "ERRORES"),
        ] + [f"  - {p}" for p in problems]
        text = "\n".join(report) + "\n"
        if a.report:
            open(a.report, "w").write(text)
        print(text)
        return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
