#!/system/bin/python3

import os
import sys
import shutil
import subprocess
import re


def load_texts():
    """UKA texts: lang/en.lang first, then lang/$UKA_LANG.lang over it (what the menu does)."""
    texts = {}
    root = os.path.join(
        os.environ.get("UKA_BIN") or os.path.dirname(os.path.abspath(__file__)), "lang"
    )
    for code in ("en", os.environ.get("UKA_LANG") or "en"):
        try:
            with open(os.path.join(root, code + ".lang"), encoding="utf-8") as f:
                for line in f:
                    key, sep, value = line.rstrip("\n").partition("=")
                    if sep and re.fullmatch(r"[A-Za-z0-9_]+", key):
                        texts[key] = value
        except OSError:
            pass
    return texts


TEXTS = load_texts()


def M(key, *args):
    """The text for KEY with its %s places filled in; the key itself if there is no such text."""
    text = TEXTS.get(key, key)
    try:
        return text % args
    except (TypeError, ValueError):
        return text


WORKDIR = os.path.join(os.environ.get("UKA_WORK") or os.getcwd(), "UnpackerSystem")
UBIFS_ROOT = os.path.join(WORKDIR, "ubifs-root")


def run(cmd, capture=False):
    if capture:
        return subprocess.check_output(cmd, stderr=subprocess.DEVNULL).decode()
    subprocess.run(cmd, check=True)


def which(name):
    return shutil.which(name)


def is_ubifs(path):
    with open(path, "rb") as f:
        data = f.read(2000)
    return b"UBI#" in data


def is_sparse(path):
    with open(path, "rb") as f:
        return f.read(4) == b"\x3a\xff\x26\xed"


def parse_log(log_path):
    extract_paths = []
    write_paths = []

    with open(log_path) as f:
        for line in f:
            if "Extracting files to:" in line:
                extract_paths.append(line.strip().split()[-1])
            elif "Writing to:" in line:
                write_paths.append(line.strip().split()[-1])

    return extract_paths, write_paths


def patch_ini(path):
    with open(path) as f:
        lines = f.readlines()

    with open(path, "w") as f:
        for line in lines:
            if "vol_flags = 0" not in line:
                f.write(line)

def patch_shell_script(path, volumes, ubi_name, ext):

    WORKDIR = os.path.join(os.environ.get("UKA_WORK") or os.getcwd(), "UnpackerSystem")
    ROOT = f"{WORKDIR}/ubifs-root"

    file_pack = shutil.which("mkfs.ubifs") or \
        "/data/data/com.termux/files/usr/bin/mkfs.ubifs"
    file_res = shutil.which("ubinize") or \
        "/data/data/com.termux/files/usr/bin/ubinize"

    with open(path) as f:
        original_lines = f.readlines()

    mkfs_lines = []
    ubinize_line = None

    # --- Парсим оригинал ---
    for line in original_lines:

        if "mkfs.ubifs" in line:
            mkfs_lines.append(line.strip())

        elif "ubinize" in line:
            ubinize_line = line.strip()

    if not mkfs_lines or not ubinize_line:
        raise RuntimeError("could not parse the mkfs or ubinize lines")

    # --- Генерируем новый скрипт ---
    new_lines = []
    new_lines.append("#!/system/bin/sh\n")
    new_lines.append(f"cd {ROOT}\n")
    
    q_match = re.search(r"-Q\s+(\d+)", ubinize_line)
    if not q_match:
        raise RuntimeError("the -Q parameter was not found in the ubinize line")
    volume_id = q_match.group(1)

    # удалить vol_size строки из .ini файла, чтобы при сборке не было ошибок по размеру блоков
    ini_path = f"{ROOT}/img-{volume_id}.ini"
    new_lines.append(f"sed -i '/^vol_size =/d' {ini_path}\n")

    # mkfs для каждого volume
    for idx, vol in enumerate(volumes):

        vol_path = f"{ROOT}/{vol}"
        out_img = f"{ROOT}/img-{volume_id}_{idx}.ubifs"

        base = re.sub(r"^/usr/sbin/mkfs\.ubifs", file_pack, mkfs_lines[idx])

        base = re.sub(r"-r\s+\$\d+", f"-r {vol_path}", base)

        # выходной ubifs всегда абсолютный
        base = re.sub(r"\s+img-.*?\.ubifs", f" {out_img}", base)

        new_lines.append(base + "\n")

    # --- ubinize ---
    new_img = f"../{ubi_name}.new.{ext}"

    ubinize_line = re.sub(r"^/usr/sbin/ubinize", file_res, ubinize_line)

    ubinize_line = re.sub(r"-o\s+\S+", f"-o {new_img}", ubinize_line)

    # заменить ini файл корректно
    ubinize_line = re.sub(
        r"\s+img-.*?\.ini",
        f" {ROOT}/img-{volume_id}.ini",
        ubinize_line
    )

    new_lines.append(ubinize_line + "\n")

    with open(path, "w") as f:
        f.writelines(new_lines)

    os.chmod(path, 0o755)

    # --- Вспомогательные файлы сохраняем гарантированно ---
    with open(f"{ROOT}/ubi_name.txt", "w") as f:
        f.write(ubi_name)

    with open(f"{ROOT}/part_exten.txt", "w") as f:
        f.write(ext)

def main():

    if len(sys.argv) < 2:
        print("\nUsage: ubifs_unpack.py <filepath>\n")
        sys.exit(1)

    img = sys.argv[1]

    if not os.path.isfile(img):
        print("\n.....%s\n" % M("ubifs_no_file"))
        sys.exit(1)

    if not is_ubifs(img):
        print("\n.....%s\n" % M("ubifs_not_ubifs"))
        sys.exit(1)

    print("\n.....%s\n" % M("ubifs_fs", img))
    print(".....%s\n" % M("unpack_unpacking", img))

    os.makedirs(WORKDIR, exist_ok=True)
    os.chdir(WORKDIR)
    shutil.rmtree(UBIFS_ROOT, ignore_errors=True)

    # sparse → raw
    if is_sparse(img):
        run(["simg2img", img, "ubi_raw.img"])
        img = "ubi_raw.img"

    file_extra = which("ubireader_extract_files") or \
        "/data/data/com.termux/files/usr/bin/ubireader_extract_files"
    file_info = which("ubireader_utils_info") or \
        "/data/data/com.termux/files/usr/bin/ubireader_utils_info"

    if not (os.path.exists(file_extra) and os.path.exists(file_info)):
        print("\n.....%s\n" % M("ubifs_no_ubireader"))
        sys.exit(1)

    with open("ubi.log", "w") as log:
        subprocess.run([file_extra, "-k", img], stdout=log, check=True)
        subprocess.run([file_info, img], stdout=log, check=True)

    os.makedirs(UBIFS_ROOT, exist_ok=True)
    shutil.move("ubi.log", os.path.join(UBIFS_ROOT, "ubi.log"))

    extract_paths, write_paths = parse_log(
        os.path.join(UBIFS_ROOT, "ubi.log")
    )

    if not extract_paths or not write_paths:
        print("\n.....%s\n" % M("ubifs_unpack_error"))
        sys.exit(1)

    # все volumes
    volumes = [
        p.split("ubifs-root/")[-1]
        for p in extract_paths
    ]

    print(".....%s" % M("ubifs_volumes"))
    for v in volumes:
        print("    ", v)

    ubi_name = os.path.splitext(os.path.basename(img))[0]
    ext = img.split(".")[-1]

    for file_path in write_paths:
        shutil.copy(file_path, UBIFS_ROOT)
        name = os.path.basename(file_path)
        target = os.path.join(UBIFS_ROOT, name)

        if name.endswith(".ini"):
            patch_ini(target)
        elif name.endswith(".sh"):
            patch_shell_script(target, volumes, ubi_name, ext)
        else:
            print(".....%s" % M("ubifs_no_patch", name))

    print("\n.....%s\n" % M("unpack_done"))


if __name__ == "__main__":
    main()