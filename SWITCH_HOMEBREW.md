# Nintendo Switch 自制软件（Homebrew）构建与运行指南

本项目已补齐任天堂主机规范（`scripts/switch_compat.gd`），并基于开源项目 [`bavvtm/godot-platform-switch`](https://github.com/bavvtm/godot-platform-switch)（匹配 `Godot 4.7.2-stable` + `libnx` + Mesa NVK）完成 Switch 自制包生成。

---

## 1. 已生成的自制包位置

直接拷贝 `build/switch/` 下的全部文件到 Switch SD 卡的 `/switch/xiazhu/` 目录：

```text
sdmc:/switch/xiazhu/
├── xiazhu.nro   (Godot 4.7.2 Switch Release 运行时)
├── xiazhu.pck   (游戏主包)
└── args.txt     (启动参数：-- --switch)
```

后续修改代码后，只需在项目根目录运行：

```bash
python tools/build_switch_hb.py
```

即可自动重新导出 `xiazhu.pck` 并同步输出目录。

---

## 2. 破解机运行要求（重要！）

1. **必须使用 Title Override（全内存模式）启动，不能从「相册」直接启动！**
   - 相册（Applet Mode）可用内存受限，直接运行 Godot 4 Vulkan/GLES3 会内存不足闪退或被拦截。
   - **正确启动方式**：在桌面按住 **`R` 键**不放的同时打开任意已安装的游戏或应用进入 **hbmenu**，再选择 **`xiazhu`** 启动。
2. **首次启动耗时**：
   - 首次运行 Mesa NVK 会为着色器编译并缓存 PSO 到 SD 卡，启动时间会比平时略长；第二次起直接读取缓存秒开。
3. **支持特性**：
   - 掌机 720p / 底座 1080p 自动切换；
   - Joy-Con 与 Pro 手柄原生输入 + 任天堂 `A` 右确认 / `B` 下取消布局 + 黑白圆标按键提示；
   - 手柄震动反馈；
   - 掌机触屏双模（点选预览 + 上滑出牌 + 列表滑动防误触）；
   - 手柄断连保护提示（断开时弹窗提示重连或点「使用触屏继续」）；
   - 原子写盘（`.tmp` 写入后替换，避免强退损档）。
