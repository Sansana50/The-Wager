# -*- coding: utf-8 -*-
"""一键生成 Nintendo Switch 自制软件（Homebrew）部署目录：
    build/switch/xiazhu.nro
    build/switch/xiazhu.pck
    build/switch/args.txt

用法：
    python tools/build_switch_hb.py
"""
import os
import shutil
import struct
import subprocess
import sys
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "build", "switch")
NRO_URL = (
    "https://github.com/bavvtm/godot-platform-switch/releases/download/"
    "v0.4.5-dev/Godot_4.7.2-stable_switch.release.nro"
)


def patch_nro_assets(nro_path, icon_jpg_path, title="下注", author="Xiazhu"):
    if not os.path.isfile(icon_jpg_path):
        return
    with open(nro_path, "rb") as f:
        data = f.read()
    nro_size = struct.unpack_from("<I", data, 0x18)[0]
    if data[nro_size:nro_size + 4] != b"ASET":
        return
    aset_hdr = data[nro_size:nro_size + 56]
    magic, ver, io, isz, no, nsz, ro, rsz = struct.unpack("<4sIQQQQQQ", aset_hdr)
    nacp = bytearray(data[nro_size + no:nro_size + no + nsz])
    romfs = data[nro_size + ro:nro_size + ro + rsz]

    with open(icon_jpg_path, "rb") as f:
        icon_bytes = f.read()

    if len(nacp) >= 0x3000:
        t_bytes = title.encode("utf-8")[:0x1FF]
        a_bytes = author.encode("utf-8")[:0xFF]
        for idx in range(16):
            off = idx * 0x300
            nacp[off:off + 0x200] = b"\x00" * 0x200
            nacp[off:off + len(t_bytes)] = t_bytes
            nacp[off + 0x200:off + 0x300] = b"\x00" * 0x100
            nacp[off + 0x200:off + 0x200 + len(a_bytes)] = a_bytes
        if len(nacp) >= 0x3070:
            v_bytes = b"1.0.0"
            nacp[0x3060:0x3070] = b"\x00" * 0x10
            nacp[0x3060:0x3060 + len(v_bytes)] = v_bytes

    new_io = 56
    new_no = new_io + len(icon_bytes)
    new_ro = new_no + len(nacp)
    new_hdr = struct.pack(
        "<4sIQQQQQQ",
        b"ASET", ver,
        new_io, len(icon_bytes),
        new_no, len(nacp),
        new_ro if rsz > 0 else 0, rsz,
    )
    with open(nro_path, "wb") as f:
        f.write(data[:nro_size])
        f.write(new_hdr)
        f.write(icon_bytes)
        f.write(nacp)
        if rsz > 0:
            f.write(romfs)
    print(f"[NRO] 已注入自定义图标与游戏名 ({title})")


def find_godot():
    env_path = os.environ.get("GODOT", "").strip()
    if env_path:
        return env_path
    for cmd in ("godot", "godot4", "Godot_v4.7.2-stable_win64_console.exe"):
        found = shutil.which(cmd)
        if found:
            return found
    candidates = [
        r"C:\Users\Administrator\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe",
        r"C:\Program Files\Godot\Godot_v4.7.2-stable_win64_console.exe",
    ]
    for p in candidates:
        if os.path.isfile(p):
            return p
    raise FileNotFoundError("未找到 Godot 4.7.2 控制台可执行文件，请设置 GODOT 环境变量。")


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    godot = find_godot()
    pck_path = os.path.join(OUT_DIR, "xiazhu.pck")
    nro_path = os.path.join(OUT_DIR, "xiazhu.nro")
    args_path = os.path.join(OUT_DIR, "args.txt")

    print("[1/3] 导出主资源包 xiazhu.pck ...")
    cmd = [godot, "--headless", "--path", ROOT, "--export-pack", "Windows Desktop", pck_path]
    res = subprocess.run(cmd)
    if res.returncode != 0 or not os.path.isfile(pck_path):
        print("导出 .pck 失败！", file=sys.stderr)
        sys.exit(res.returncode or 1)

    if not os.path.isfile(nro_path):
        print(f"[2/3] 下载 Switch 4.7.2 运行时 ({NRO_URL}) ...")
        urllib.request.urlretrieve(NRO_URL, nro_path)
    else:
        print(f"[2/3] 复用已有运行时：{nro_path}")

    patch_nro_assets(nro_path, os.path.join(OUT_DIR, "icon_256.jpg"), "下注", "Xiazhu")

    print("[3/3] 写入 args.txt ...")
    with open(args_path, "w", encoding="utf-8", newline="\n") as f:
        f.write("--\n--switch\n")

    print("\n构建完成！请将以下整个文件夹复制到 Switch SD 卡的 /switch/xiazhu/：")
    for name in ("xiazhu.nro", "xiazhu.pck", "args.txt"):
        p = os.path.join(OUT_DIR, name)
        print(f"  - {p} ({os.path.getsize(p):,} bytes)")


if __name__ == "__main__":
    main()
