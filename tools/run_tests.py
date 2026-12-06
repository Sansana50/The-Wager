# -*- coding: utf-8 -*-
"""一键跑全量 GDScript 测试（支持并行与自动同步文档测试计数）。

跑法：
    python tools/run_tests.py            # 全部（默认 4 路并行）
    python tools/run_tests.py test_ui    # 只跑名字含 test_ui 的
    python tools/run_tests.py --jobs 1   # 串行跑

判据与 README 一致：退出码为 0、输出没有「^  FAIL」行、没有「SCRIPT ERROR」。
全部通过退出 0，否则退出 1。
环境变量 GODOT 可覆盖引擎路径，TEST_JOBS 可覆盖并行数。
"""
import concurrent.futures
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FAIL_RE = re.compile(r"(?m)^\s{1,4}FAIL")
TEST_COUNT_RE = re.compile(r"<!--\s*TEST_COUNT\s*-->\d+<!--\s*/TEST_COUNT\s*-->")
TESTS_DIR = os.path.join(ROOT, "tests")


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
    for path in candidates:
        if os.path.isfile(path):
            return path
    return candidates[0]


GODOT = find_godot()


def run_one(path):
    rel = "res://" + os.path.relpath(path, ROOT).replace("\\", "/")
    cmd = [GODOT, "--headless", "--path", ROOT, "--script", rel]
    with tempfile.TemporaryDirectory(prefix="godot_test_") as tmpdir:
        env = os.environ.copy()
        env["APPDATA"] = tmpdir
        env["XDG_DATA_HOME"] = tmpdir
        try:
            p = subprocess.run(cmd, capture_output=True, timeout=240, env=env)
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


def sync_doc_test_count(count):
    replacement = "<!-- TEST_COUNT -->%d<!-- /TEST_COUNT -->" % count
    for doc_name in ("README.md", "HANDOFF.md"):
        doc_path = os.path.join(ROOT, doc_name)
        if not os.path.isfile(doc_path):
            continue
        with open(doc_path, "r", encoding="utf-8") as f:
            text = f.read()
        new_text = TEST_COUNT_RE.sub(replacement, text)
        if new_text != text:
            with open(doc_path, "w", encoding="utf-8", newline="\n") as f:
                f.write(new_text)


def parse_args(argv):
    jobs = int(os.environ.get("TEST_JOBS", "4"))
    filter_kw = ""
    i = 0
    while i < len(argv):
        arg = argv[i]
        if arg in ("-j", "--jobs") and i + 1 < len(argv):
            jobs = max(1, int(argv[i + 1]))
            i += 2
            continue
        if arg.startswith("--jobs="):
            jobs = max(1, int(arg.split("=", 1)[1]))
            i += 1
            continue
        if not arg.startswith("-") and not filter_kw:
            filter_kw = arg
        i += 1
    return filter_kw, jobs


def main():
    filter_kw, jobs = parse_args(sys.argv[1:])
    if not os.path.isfile(GODOT):
        print("找不到 Godot: %s（可用环境变量 GODOT 指定或加入 PATH）" % GODOT)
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

    t0 = time.time()
    passed = []
    failed = []
    total = len(paths)
    workers = min(jobs, total)

    with concurrent.futures.ThreadPoolExecutor(max_workers=workers) as pool:
        future_to_path = {pool.submit(run_one, p): p for p in paths}
        done_count = 0
        for fut in concurrent.futures.as_completed(future_to_path):
            done_count += 1
            path = future_to_path[fut]
            name = os.path.basename(path)[:-3]
            ok, why = fut.result()
            mark = "ok  " if ok else "FAIL"
            print("[%2d/%d] %s %s%s" % (done_count, total, mark, name, ("  <- " + why) if why else ""))
            sys.stdout.flush()
            (passed if ok else failed).append(name)

    elapsed = time.time() - t0
    print("")
    print("RESULT pass=%d fail=%d (%.1fs, jobs=%d)" % (len(passed), len(failed), elapsed, workers))
    if failed:
        print("FAILED: " + ", ".join(sorted(failed)))
        return 1
    if not filter_kw:
        sync_doc_test_count(total)
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
