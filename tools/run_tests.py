# -*- coding: utf-8 -*-
"""一键跑全量 GDScript 测试（46 个）。

跑法：
    python tools/run_tests.py            # 全部
    python tools/run_tests.py test_ui    # 只跑名字含 test_ui 的

判据与 README 一致：退出码为 0、输出没有「^  FAIL」行、没有「SCRIPT ERROR」。
全部通过退出 0，否则退出 1。
环境变量 GODOT 可覆盖引擎路径。
"""
import io
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.environ.get(
    "GODOT",
    r"C:\Users\Administrator\Downloads\Godot_v4.7.2-stable_win64.exe"
    r"\Godot_v4.7.2-stable_win64_console.exe",
)
FAIL_RE = re.compile(r"(?m)^\s{1,4}FAIL")
TESTS_DIR = os.path.join(ROOT, "tests")


def run_one(path):
    rel = "res://" + os.path.relpath(path, ROOT).replace("\\", "/")
    cmd = [GODOT, "--headless", "--path", ROOT, "--script", rel]
    try:
        p = subprocess.run(cmd, capture_output=True, timeout=240)
    except subprocess.TimeoutExpired:
        return False, "TIMEOUT(240s)"
    out = (p.stdout + b"\n" + p.stderr).decode("utf-8", "replace")
    bad = []
    if p.returncode != 0:
        bad.append("rc=%d" % p.returncode)
    m = FAIL_RE.search(out)
    if m:
        line = out[m.start():m.start() + 200].splitlines()[0]
        bad.append(line.strip())
    if "SCRIPT ERROR" in out:
        bad.append("SCRIPT ERROR")
    return (not bad), "; ".join(bad)


def main():
    filter_kw = sys.argv[1] if len(sys.argv) > 1 else ""
    if not os.path.isfile(GODOT):
        print("找不到 Godot: %s（可用环境变量 GODOT 指定）" % GODOT)
        return 1
    paths = sorted(
        os.path.join(TESTS_DIR, n)
        for n in os.listdir(TESTS_DIR)
        if n.endswith(".gd") and not n.endswith(".uid")
    )
    if filter_kw:
        paths = [p for p in paths if filter_kw in os.path.basename(p)]
    if not paths:
        print("tests/ 下没有匹配的测试")
        return 1

    passed = []
    failed = []
    total = len(paths)
    for i, path in enumerate(paths, 1):
        name = os.path.basename(path)[:-3]
        ok, why = run_one(path)
        mark = "ok  " if ok else "FAIL"
        print("[%2d/%d] %s %s%s" % (i, total, mark, name, ("  <- " + why) if why else ""))
        sys.stdout.flush()
        (passed if ok else failed).append(name)

    print("")
    print("RESULT pass=%d fail=%d" % (len(passed), len(failed)))
    if failed:
        print("FAILED: " + ", ".join(failed))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
