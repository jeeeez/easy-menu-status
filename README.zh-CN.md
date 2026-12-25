# Tide

基于 **Swift（AppKit + SwiftUI）** 构建的轻量级原生 macOS 菜单栏启动器与浏览器链接路由工具。

[English](./README.md) | **简体中文**

> **支持系统：** macOS 13.0+（Ventura 及以上）· Apple Silicon（`arm64`）

---

## 核心功能

- **极致轻量**：打包体积约 **5.6 MB**，启动快、内存占用低
- **Quick Command 命令面板**：
  - 非激活 `NSPanel`，支持跨桌面 Space 与全屏应用之上弹出
  - 跟随鼠标所在屏幕唤出，打开 Settings 时自动出现在同一块屏幕
  - 支持在设置中**直接按键录入**全局快捷键（默认 `⌘ Space`）
  - 完整支持文本编辑快捷键（`⌘C` / `⌘V` / `⌘X` / `⌘A` / `⌘Z` / `⇧⌘Z`）
- **Commands 与智能匹配**：
  - 支持动作：`copy-value`、`execute-command`、`open-in-browser`、`browser-window`（内嵌 `WKWebView`）、`open-settings`、`quit-app`
  - 对需要输入参数的命令支持两步确认（例如：`哈哈哈` → `Google 哈哈哈` → 回车执行）
  - URL、Shell 命令、Value、**显示文本（Label）**与**描述（Description）**均支持模板变量：`{{query}}`、`{{encodedQuery}}`、`{{rawQuery}}`、`{{CommandValue}}`
  - 别名支持通配符 `*`（如 `*`、`open*`、`*jira*`），优先级低于精确/前缀/子串匹配
  - Tide 内置/自定义命令排序优先级始终高于系统应用
  - `{{CommandValue}}` 仅对当前可见项异步刷新；设置 `autoUpdateInterval > 0` 时显示倒计时，支持全局或单命令独立配置 4 种样式（数字、背景填充、边框跑马灯、底部进度条）
  - 内置数学表达式计算器（支持 `+`、`-`、`*`/`×`、`/`/`÷`、`%`、`^` 及括号）
- **应用搜索**：
  - 自动扫描 `/Applications`、`~/Applications`、`/System/Applications` 与 Finder
  - 缓存原生高清图标，支持 `全部` / `允许` / `已屏蔽` 筛选与黑名单管理
- **浏览器路由**：
  - 自动发现已安装浏览器（Chrome、Chromium、Dia、Edge、Brave、Arc、Vivaldi、Opera、Firefox、Safari 以及 macOS 注册的其他 `https` 处理器）
  - 自动级联读取 Chromium 系 `Local State` 与 Firefox `profiles.ini` 中的 Profile
  - 支持域名匹配规则、缺失浏览器/Profile 状态检测
  - 可选注册为系统默认浏览器（已是默认时自动跳过，避免重复弹窗）
- **内置主题**：
  - 提供 `Alfred Classic`、`Ulm`、`Celadon`、`Urushi` 四套差异鲜明的内置主题，全 App（面板 + Settings）同步生效
- **图标系统**：
  - 内置 16 个极简 `currentColor` SVG 图标（`wave`、`anchor`、`compass`、`bolt`、`sparkle`、`terminal`、`command`、`moon`、`sun`、`leaf`、`coffee`、`orbit`、`cat`、`flame`、`snowflake`、`figure.run.circle.fill`）
  - 默认自动跟随当前主题强调色，也可在图标高级设置弹窗中自定义颜色与尺寸
  - 下拉图标选择器支持 `内置` / `本地` 双 Tab 切换与缩略图预览；支持从文件导入、剪贴板粘贴（无图片自动禁用）、重命名（自动更新配置引用）、访达定位与删除
- **原生 Settings 与多语言**：
  - 左侧菜单栏支持点击顶部 Tide 图标收起为窄图标栏，以及拖拽分隔线自由调整宽度
  - 左侧底部配置文件路径支持一键点击复制
  - 快捷键：`⌘S` 保存、`⌘R` 重新加载、`⌘W` 关闭窗口（有未保存修改时弹窗提醒）
  - 内置 **English** 与 **简体中文** 语言包

---

## 环境要求

- macOS 13.0（Ventura）及以上
- Apple Silicon（`arm64`）Mac（`build-app.sh` 默认仅构建 `arm64`）
- Xcode / Xcode Command Line Tools（Swift 5.9+）

---

## 构建与安装

```bash
native/Tide/scripts/build-app.sh
```

构建产物位于：`native/Tide/build/Tide.app`

安装或更新到 `/Applications/Tide.app`：

```bash
pkill -x Tide 2>/dev/null || true
rm -rf /Applications/Tide.app
ditto native/Tide/build/Tide.app /Applications/Tide.app
xattr -cr /Applications/Tide.app
open /Applications/Tide.app
```

---

## 配置与日志

- **配置文件**：`~/tide.config.json`（支持 JSONC 注释与尾逗号；自动备份至 `~/tide.config.json.bak`）
- **本地图标目录**：`~/Library/Application Support/Tide/icons`
- **日志目录**：`~/Library/Logs/Tide/`（`info.log`、`warn.log`、`error.log`，单文件上限 2 MB 自动轮转）

---

## 如何贡献

### 目录结构

```text
assets/
  icon.icns                # 应用图标
  icons/                   # 内置 currentColor SVG 图标
native/Tide/
  Package.swift            # Swift Package 清单
  scripts/build-app.sh     # Release 构建与 .app 打包脚本
  Sources/Tide/
    AppMain.swift          # 程序入口与主菜单（File / Edit）
    Models/                # 配置模型与内置主题定义
    Core/                  # 主控制器、快捷键、搜索、路由、图标、数学计算、国际化
      Locales/             # 语言包（LocaleEN、LocaleZHHans）
    UI/                    # Quick Command 面板、Settings 窗口、主题化组件、WKWebView
```

### 贡献流程

1. Fork 本仓库或从 `main` 切出新分支。
2. 保持改动范围清晰，遵循现有 SwiftUI / AppKit 代码风格。
3. 新增 UI 文案时，请同步添加到 `LocaleEN.swift` 和 `LocaleZHHans.swift`，避免硬编码。
4. 本地执行 `native/Tide/scripts/build-app.sh` 确保零错误构建，并手动验证核心功能。
5. 提交 Pull Request 并简要说明改动内容。

---

## 开源协议

MIT
