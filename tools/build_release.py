# -*- coding: utf-8 -*-
"""一键出正式包：先跑全量测试，通过后按 export_presets.cfg 导出 Windows / Android。

跑法：
    python tools/build_release.py              # 测试 + Windows + Android
    python tools/build_release.py windows      # 只出 Windows（仍会先跑测试）
    python tools/build_release.py --skip-tests # 跳过测试（不推荐）
环境变量 GODOT 可覆盖引擎路径。
"""
import os
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.environ.get(
    "GODOT",
    r"C:\Users\Administrator\Downloads\Godot_v4.7.2-stable_win64.exe"
    r"\Godot_v4.7.2-stable_win64_console.exe",
)
BUILD = os.path.join(ROOT, "build")

PRESETS = [
    ("windows", "Windows Desktop", os.path.join(BUILD, "下注_v1.0.exe"), ["下注_v1.0.exe", "下注_v1.0.pck"]),
    ("android", "Android", os.path.join(BUILD, "下注_v1.0.apk"), ["下注_v1.0.apk"]),
]


def run_tests():
    print("== 1/2 全量测试 ==")
    r = subprocess.run([sys.executable, os.path.join(ROOT, "tools", "run_tests.py")], cwd=ROOT)
    return r.returncode == 0


def export_one(key, preset, out_path, artifacts):
    print("\n== 导出 %s（预设 %s）==" % (key, preset))
    cmd = [GODOT, "--headless", "--path", ROOT, "--export-release", preset, out_path]
    t0 = time.time()
    r = subprocess.run(cmd, cwd=ROOT, timeout=900)
    ok = r.returncode == 0 and os.path.exists(out_path)
    print("  退出码 %d，用时 %.0fs" % (r.returncode, time.time() - t0))
    for name in artifacts:
        p = os.path.join(BUILD, name)
        if os.path.exists(p):
            st = os.stat(p)
            print("  %-22s %8.1f MB  %s" % (name, st.st_size / 1e6, time.strftime("%Y-%m-%d %H:%M", time.localtime(st.st_mtime))))
        else:
            print("  %-22s 缺失" % name)
            ok = False
    return ok


def main():
    args = [a for a in sys.argv[1:]]
    skip_tests = "--skip-tests" in args
    args = [a for a in args if not a.startswith("--")]
    only = args[0] if args else "all"

    if not os.path.isfile(GODOT):
        print("找不到 Godot: %s（可用环境变量 GODOT 指定）" % GODOT)
        return 1
    os.makedirs(BUILD, exist_ok=True)

    if not skip_tests:
        if not run_tests():
            print("\n测试没有全绿，已中止导出。")
            return 1

    results = []
    for key, preset, out_path, artifacts in PRESETS:
        if only not in ("all", key):
            continue
        results.append((key, export_one(key, preset, out_path, artifacts)))

    print("\n== 结果 ==")
    bad = 0
    for key, ok in results:
        print("  %-8s %s" % (key, "OK" if ok else "FAIL"))
        bad += 0 if ok else 1
    if bad:
        print("提示：Android 导出失败通常是没装导出模板 / Android SDK、JDK（见 README 打包一节）。")
        return 1
    print("全部导出成功。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
