# Keybind Manager — Noctalia Shell Plugin

可视化管理 niri / Hyprland 快捷键的 Noctalia Shell 插件。

## ✨ 功能

- 🔍 **搜索** — 模糊搜索按键、动作、注释
- 📂 **分类** — 自动从配置注释提取分类（`// #"分类名"`）
- ⚠️ **冲突检测** — 自动标记重复的快捷键绑定
- ⌨️ **可视化编辑** — 按键录制 + 修饰键勾选
- 📁 **多文件** — 递归解析 `include` 引用的配置文件
- 🔄 **双合成器** — 支持 niri (KDL) 和 Hyprland (conf)

## 📦 安装

```bash
# 克隆到 Noctalia 插件目录
git clone <repo-url> ~/.config/noctalia/plugins/keybind-manager

# 或者复制
cp -r /path/to/noctalia-keybind-manager ~/.config/noctalia/plugins/keybind-manager
```

### 注册插件

编辑 `~/.config/noctalia/plugins.json`，添加：

```json
{
  "keybind-manager": {
    "enabled": true
  }
}
```

### 重启 Noctalia

```bash
killall qs && qs -p ~/.config/noctalia/noctalia-shell
```

### 添加到 Bar

在 Noctalia Settings → Bar 中添加 Keybind Manager widget。

## 🎮 使用

- **点击 Bar 图标** 或绑定快捷键打开面板
- **搜索栏** 支持模糊匹配
- **点击任意快捷键** 打开编辑弹窗
- **录制按钮** 按下新的快捷键组合
- **保存/删除** 修改或移除快捷键

### 绑定快捷键（niri）

```kdl
binds {
    Mod+B { spawn-sh "qs -c noctalia-shell ipc call plugin:keybind-manager toggle"; }
}
```

## ⚙️ 设置

在 Noctalia Settings → Plugins → Keybind Manager 中配置：

| 选项 | 说明 | 默认值 |
|------|------|--------|
| 合成器 | niri / Hyprland / 自动检测 | auto |
| 配置路径 | 自定义配置文件路径 | 自动 |
| 显示分类 | 是否显示分类标签 | true |

## 📝 niri 配置分类

在 niri 配置的 `binds {}` 块中用注释定义分类：

```kdl
binds {
    // #"窗口管理"
    Mod+H { focus-column-left; }
    Mod+L { focus-column-right; }

    // #"应用启动"
    Mod+Return { spawn "kitty"; }
    Mod+Space { spawn-sh "qs -c noctalia-shell ipc call launcher toggle"; }

    // #"系统"
    Mod+Escape { toggle-keyboard-shortcuts-inhibit; }
}
```

## 🏗️ 目录结构

```
keybind-manager/
├── manifest.json          # 插件元数据
├── Panel.qml              # 主界面（列表+搜索+分类）
├── EditDialog.qml         # 编辑弹窗（按键录制+编辑）
├── BarWidget.qml          # Bar 上的图标 widget
├── Settings.qml           # 插件设置页面
├── scripts/
│   └── kdl-parser.js      # KDL/Hyprland 配置解析器
├── preview.png            # 预览图
└── README.md
```

## 📋 TODO

- [ ] 写回配置文件（保存修改到 .kdl/.conf）
- [ ] 添加新快捷键
- [ ] 拖拽排序
- [ ] 导出/导入快捷键配置
- [ ] Hyprland 写回支持
- [ ] 快捷键冲突自动修复建议

## 🙏 致谢

- [Noctalia Shell](https://noctalia.dev) — 插件框架
- [DankMaterialShell](https://github.com/AvengeMedia/DankMaterialShell) — 快捷键管理器的灵感来源
- [niri](https://github.com/niri-wm/niri) — 窗口合成器

## 📄 License

MIT
