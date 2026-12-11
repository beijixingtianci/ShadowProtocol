# ShadowProtocol
**建国大学 计算机工学 毕设**

读取 Python 程序化关卡生成（PCG）流水线的输出，直接变成可游玩的潜行游戏的 Godot 项目。

[한국어](README.md) | 简体中文

---

## 仓库结构

仓库分为 `demo/` 和 `stealth_pcg/` 两个文件夹。

| 文件夹 | 作用 |
|---|---|
| `demo/` | Godot 游戏客户端。场景、脚本、关卡 JSON、音效、测试都在这里。 |
| `stealth_pcg/` | Python 关卡生成流水线（语法 → 布局 → 进化 → 模拟 → 序列化）。 |

```
ShadowProtocol/
├── demo/                       # Godot 4.6 项目 — 要打开的是这个文件夹
│   ├── project.godot           # Godot 项目文件
│   ├── scenes/                 # TitleScreen · StartScreen · Main
│   ├── scripts/                # 玩家 · 守卫 AI · 紧张度 · 音乐 · UI · 设置
│   ├── levels/                 # 生成的 level_data.json（游戏读取的文件）
│   ├── assets/audio/ogg/       # BGM · 音效（OpenGameArt，CC0）
│   ├── tests/                  # Godot 侧测试脚本
│   ├── tools/                  # 试玩记录分析（analyze_playtests.py）
│   ├── export_for_godot.py     # stealth_pcg → level_data.json 转换脚本
│   ├── README.md               # 详细说明（韩文）
│   ├── README.zh-CN.md         # 详细说明（中文）
│   └── HOW_TO_RUN.md           # 运行 · 测试者须知（韩中对照）
└── stealth_pcg/                # Python PCG 包
    ├── core/                   # 图 · 类型定义
    ├── grammar/                # 图语法规则（结构 · 属性）
    ├── layout/                 # 空间布局与共享墙推导
    ├── curves/                 # 紧张度曲线 · DTW 适应度
    ├── simulation/             # 守卫移动 · 侦测模拟
    ├── evolution/              # 遗传算法优化
    ├── export/                 # JSON 序列化（schema v2）
    ├── visualization/          # 图 · 曲线可视化
    ├── tests/                  # 流水线单元测试
    ├── demo.py                 # 流水线演示
    └── gui.py                  # GUI 生成器
```

---

## 快速开始

### 1. 运行游戏

1. 在 Godot 4.6.x 中选择 **Import** → 打开 `demo/project.godot`。
2. 首次打开会自动导入资源（几十秒到 1 分钟）。
3. 按 **F5**，出现标题画面即正常。

### 2. 重新生成关卡

在 `demo/` 目录下执行。`export_for_godot.py` 会自动找到上一级的 `stealth_pcg/`。

```bash
cd demo
python export_for_godot.py --seed 42 --curve double_peak
```

会更新 `demo/levels/level_data.json`。也可以在游戏内的**开始任务**画面选择曲线和参数，执行同样的流程。

---

## 环境要求

- Godot **4.6.x**（基准版本 4.6.2）
- Python **3.12 以上** — 只用标准库，不需要额外 `pip install`。

---

## 详细文档

- [运行 · 操作 · 测试者须知](demo/HOW_TO_RUN.md)
- [详细说明（韩文）](demo/README.md)
- [详细说明（中文）](demo/README.zh-CN.md)
- [Godot–Python 联动说明](demo/integration_prompt.md)
