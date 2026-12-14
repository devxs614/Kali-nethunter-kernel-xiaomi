#!/usr/bin/env python3
"""Aplica un parche de forma "inteligente" sobre un árbol git.

Pensado para los parches del kali-nethunter-kernel-builder, que se escribieron
contra un 4.14 más antiguo que el árbol mojito (4.14.357-openela). El árbol ya
trae algunos de los cambios (backports de stable, SPDX, etc.), lo que hace
que `git apply` rechace el parche entero aunque solo sobren unos pocos hunks.

Algoritmo:
  1. Si el parche aplica limpio, se aplica tal cual.
  2. Si no, se analiza fichero a fichero y hunk a hunk:
       - hunk que aplica hacia delante              -> se conserva
       - hunk que solo aplica al revés (-R)         -> ya está en el árbol: se omite
       - fichero nuevo que ya existe idéntico       -> se omite
       - cualquier otro caso                        -> CONFLICTO real
  3. Si hay conflictos reales, no se toca nada y se sale con código 2.
     Si no, se aplica el parche filtrado y se informa de lo omitido.

Uso: smartpatch.py [--check] <parche> [--report fichero]
Códigos de salida: 0 aplicado (o aplicable con --check), 2 conflicto, 1 error.
"""
import os
import re
import subprocess
import sys
import tempfile


def git_apply(patch_text, *args):
    # latin-1 = transparente byte a byte (los parches de drivers traen binarios/no-UTF-8).
    with tempfile.NamedTemporaryFile("w", suffix=".patch", delete=False,
                                     encoding="latin-1", newline="") as f:
        f.write(patch_text)
        path = f.name
    try:
        r = subprocess.run(["git", "apply", *args, path],
                           stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        return r.returncode == 0, r.stderr
    finally:
        os.unlink(path)


def split_patch(text):
    """Devuelve (preambulo, [ (cabecera_fichero, [hunks]) ])."""
    lines = text.splitlines(keepends=True)
    files, pre, cur = [], [], None
    i = 0
    while i < len(lines):
        ln = lines[i]
        if ln.startswith("diff --git "):
            cur = {"header": [ln], "hunks": []}
            files.append(cur)
        elif cur is None:
            pre.append(ln)
        elif ln.startswith("@@"):
            cur["hunks"].append([ln])
        elif cur["hunks"]:
            # El separador de firma "-- \n" del final de git format-patch no es parte del hunk.
            if ln == "-- \n" and i + 1 < len(lines) and re.match(r"^\d", lines[i + 1]):
                break
            cur["hunks"][-1].append(ln)
        else:
            cur["header"].append(ln)
        i += 1
    return pre, files


def file_path(header):
    for ln in header:
        if ln.startswith("+++ "):
            p = ln[4:].strip()
            return p[2:] if p.startswith("b/") else p
    m = re.match(r"diff --git a/(\S+) b/(\S+)", header[0])
    return m.group(2) if m else "?"


def is_new_file(header):
    return any(ln.startswith("new file mode") or ln.strip() == "--- /dev/null" for ln in header)


def main():
    args = sys.argv[1:]
    check_only = "--check" in args
    report = None
    if "--report" in args:
        report = args[args.index("--report") + 1]
    positional = [a for a in args if not a.startswith("--") and a != report]
    if len(positional) != 1:
        print(__doc__)
        return 1
    patch = open(positional[0], encoding="latin-1", newline="").read()

    ok, _ = git_apply(patch, "--check")
    if ok:
        if not check_only:
            ok, err = git_apply(patch)
            if not ok:
                print(err, file=sys.stderr)
                return 1
        print("CLEAN: el parche aplica limpio")
        return 0

    _, files = split_patch(patch)
    kept, skipped, conflicts = [], [], []
    for f in files:
        hdr, hunks = f["header"], f["hunks"]
        path = file_path(hdr)
        whole = "".join(hdr) + "".join("".join(h) for h in hunks)
        if git_apply(whole, "--check")[0]:
            kept.append(whole)
            continue
        if is_new_file(hdr):
            if os.path.exists(path):
                # ¿El fichero ya existe con el mismo contenido? (aplicar al revés lo borraría)
                if git_apply(whole, "--check", "-R")[0]:
                    skipped.append(f"{path} (fichero nuevo ya presente e idéntico)")
                    continue
            conflicts.append(f"{path} (fichero nuevo que choca con uno existente)")
            continue
        if not os.path.exists(path):
            conflicts.append(f"{path} (el fichero no existe en este árbol: parche no aplicable)")
            continue
        if not hunks:  # cambios de modo/renombres sin hunks
            conflicts.append(f"{path} (cabecera sin hunks no aplicable)")
            continue
        good = []
        for idx, h in enumerate(hunks, 1):
            one = "".join(hdr) + "".join(h)
            if git_apply(one, "--check")[0]:
                good.append(h)
            elif git_apply(one, "--check", "-R")[0]:
                skipped.append(f"{path} hunk #{idx} ({h[0].strip()[:60]}) ya presente")
            else:
                conflicts.append(f"{path} hunk #{idx} ({h[0].strip()[:60]})")
        if good:
            kept.append("".join(hdr) + "".join("".join(h) for h in good))

    lines = [f"OMITIDO  {s}" for s in skipped] + [f"CONFLICTO {c}" for c in conflicts]
    for ln in lines:
        print(ln)
    if report:
        with open(report, "w") as r:
            r.write("\n".join(lines) + "\n")

    if conflicts:
        print(f"RESULTADO: {len(conflicts)} conflicto(s) real(es); no se aplica nada")
        return 2

    filtered = "".join(kept)
    ok, err = git_apply(filtered, "--check")
    if not ok:
        print("El parche filtrado no aplica:\n" + err, file=sys.stderr)
        return 2
    if not check_only:
        ok, err = git_apply(filtered)
        if not ok:
            print(err, file=sys.stderr)
            return 1
    print(f"RESULTADO: aplicado con {len(skipped)} hunk(s)/fichero(s) ya presentes omitidos")
    return 0


if __name__ == "__main__":
    sys.exit(main())
