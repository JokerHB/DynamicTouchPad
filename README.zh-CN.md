# DynamicTouchPad

[English](README.md) | 简体中文

DynamicTouchPad 是一个轻量级的 macOS 菜单栏应用。在 MacBook 内置触控板或 Magic Trackpad 上，用单指沿左右边缘上下滑动可调节亮度和音量，沿上下边缘左右滑动可调节播放进度。

[下载最新版（通用二进制）与校验文件](https://github.com/JokerHB/DynamicTouchPad/releases/latest) · 需要 macOS 13 或更高版本 · 支持 Apple 芯片与 Intel Mac

| 起始边缘 | 向上滑动 | 向下滑动 |
| --- | --- | --- |
| 左边缘 | 提高亮度 | 降低亮度 |
| 右边缘 | 提高音量 | 降低音量 |

表中是默认映射。左右两侧都可以独立设置为亮度、音量或关闭。

## 调节播放进度

沿**上边缘或下边缘**向右滑动快进，向左滑动快退。从角落起滑时，初始滑动方向决定本次手势的功能。

**首次使用 QQ 音乐和哔哩哔哩时**，先将应用移入「应用程序」，打开设置，点击 **Accessibility…**。如果信任本应用，请在「系统设置 → 隐私与安全性 → 辅助功能」中允许 DynamicTouchPad 控制其他应用。这项权限范围较广，调节亮度、音量和通过系统「正在播放」调节进度无需此权限。更换临时签名版本后，可能需要重新授权并重启应用。

| 播放器 | 使用方法 |
| --- | --- |
| Mac 版 QQ 音乐 | 将 QQ 音乐置于前台，使用默认快退、快进快捷键 ⇧⌘← 和 ⇧⌘→。 |
| Edge、Chrome 或 Safari 中的哔哩哔哩 | 将视频或番剧页面置于前台。若光标在搜索框、弹幕框或评论区，请先点击播放器。浏览器需要能通过辅助功能提供当前页面地址。手势使用播放器的 ← 和 → 快捷键。 |
| 其他播放器 | 需要通过 macOS「正在播放」提供播放状态、当前进度和总时长，并支持系统进度控制。 |

短滑触发一次快捷键，继续滑动可重复触发。实测两款播放器通常每次跳转约 5 秒。屏幕提示显示发出的指令，实际跳转时长及暂停时能否调节取决于播放器。应用不会向其他网站、后台应用或文本输入框发送快捷键。使用系统进度控制时，屏幕提示显示目标时间和总时长，默认灵敏度下滑动触控板宽度的 10% 可调节约 6 秒。

## 安装

1. 前往 [Releases](https://github.com/JokerHB/DynamicTouchPad/releases/latest)，下载 ZIP 和文件名对应的 `.sha256` 校验文件并放在同一目录，然后执行：

   ```sh
   shasum -a 256 -c DynamicTouchPad-0.3.1-universal.zip.sha256
   ```

   看到 `OK` 即表示校验通过。
2. 解压 ZIP，将 `DynamicTouchPad.app` 拖入「应用程序」文件夹。当前构建采用 ad-hoc 签名，未经 Apple 公证；如果 macOS 阻止打开，请先确认文件来源与校验结果，再参考 Apple 的[官方说明](https://support.apple.com/en-us/102445)处理，或[从源码构建](#构建与测试)。
3. 打开 DynamicTouchPad，在触控板四周各 8% 的区域内（默认值）用单指沿边缘滑动。从触控板中央开始滑动、按住触控板或鼠标按键拖动，或放下第二根手指都会取消识别；正常的系统光标移动不受影响。
4. 点击 **Done** 可关闭设置窗口，应用会继续在菜单栏运行。在菜单栏菜单中，可以打开设置或关于窗口、暂停或恢复手势，或退出应用。如果隐藏了菜单栏图标，从「应用程序」或 Spotlight 再次打开 DynamicTouchPad 即可回到设置。

## 手势与设置

在设置窗口中，可以分别调整两侧映射、边缘宽度、灵敏度、方向、触觉反馈和界面显示：

| 设置项 | 说明 |
| --- | --- |
| **Enable gestures** | 手势总开关；也可以从菜单栏暂停或恢复。 |
| **Left edge** / **Right edge** | 分别选择 **Brightness**、**Volume** 或 **Off**。 |
| **Seek playback** | **Top edge** 和 **Bottom edge** 分别控制上下边缘的进度手势，默认均开启。 |
| **Edge width** | 四条边缘的起滑区域宽度，范围 4%–15%，默认 8%。调大更容易触发，调小可减少误触。 |
| **Sensitivity** | 灵敏度，范围 0.50×–2.00×，默认 1.25×；越高则相同滑动距离的调节幅度越大。 |
| **Reverse vertical swipes** | 仅反转垂直滑动方向，开启后向下滑为提高、向上滑为降低。 |
| **Haptic feedback** | 触觉反馈开关。沿任意边缘滑动时，滑得越快，反馈越密集。 |
| **Show level on screen** | 每次调节后在屏幕底部短暂显示当前级别或目标播放进度。 |
| **Show menu bar icon** | 显示或隐藏菜单栏图标；设置为隐藏后仍可通过重新打开应用进入设置。 |
| **Launch at login** | 登录时后台启动，见下节。 |

手势只识别一根手指，并且必须在已启用的边缘区域内开始。松开全部手指后，下一次滑动会重新开始识别。若触控板或鼠标按键处于按下状态，当前手势会被取消。手势启用时，窗口顶部会短暂显示最近一次操作结果，随后恢复显示连接状态；旁边的循环箭头按钮用于重新连接触控板（暂停手势时该按钮会隐藏）。

## 登录时启动

从「应用程序」打开 DynamicTouchPad，在设置中打开 **Launch at login**。该选项默认关闭。若 macOS 要求批准，点击 **Login Items…**，并在系统设置中允许 DynamicTouchPad。

启用后，登录或重启 Mac 时应用会在后台启动，不会自动弹出设置窗口，并沿用之前的手势暂停状态和菜单栏图标设置。需要查看设置时，再次从「应用程序」或 Spotlight 打开 DynamicTouchPad。关闭 **Launch at login** 会移除登录项，但不会退出当前正在运行的应用。

## 关于与更新

在菜单栏菜单中选择 **About DynamicTouchPad**，或点击设置窗口底部的 **About**，即可打开关于窗口。窗口会显示应用图标、已安装的版本号和构建号。点击 **Check for Updates…** 会向 GitHub 查询最新正式版：如果存在更新，窗口会显示新版本号以及 **Download…** 按钮，点击后在浏览器中打开对应的 GitHub Release 页面；应用本身不会下载或安装更新。如果当前已是最新版本，窗口会显示 “You're up to date.”。**GitHub** 与 **Releases** 链接也会在默认浏览器中打开。

更新检查是手动的，只在点击按钮时进行。应用会向公开的 `/releases/latest` 页面发送一次 `HEAD` 请求并跟随重定向；与任何网络请求一样，GitHub 会收到请求的 IP 地址和 User-Agent，其中包含已安装的版本号。该请求不会使用你的 GitHub 账号，也不会保留 Cookie。应用不会在启动时或后台自动检查，也不需要账号。如果无法连接 GitHub 或 GitHub 返回错误，窗口会显示失败原因，可以直接重试。

## 硬件与兼容性

- **触觉反馈**：每次触觉反馈都会发送给识别到该次滑动的触控板。开启 **Haptic feedback** 并连接 Magic Trackpad 后（若应用已在运行，先点击顶部的重新连接按钮刷新），设置中会出现 **Test Magic Trackpad**；点击后，它会向每块已连接的 Magic Trackpad 发送一次脉冲。显示 **Pulse sent** 仅表示 macOS 接受了请求。如果没有感觉到反馈，请检查系统设置中的触控板触觉反馈选项（Force Click and haptic feedback），然后点击顶部的重新连接按钮再试。原版非 Force Touch 触控板没有触觉执行器。
- **重新连接**：接入或重新连接 Magic Trackpad、切换音频输出设备后，点击设置窗口顶部的重新连接按钮，可重新连接触控板并重新检测亮度、音量是否可用。应用从睡眠唤醒时也会自动重新连接；触觉反馈需要兼容的硬件和 macOS 触觉设置。
- **屏幕亮度**：优先控制当前活跃的内置屏幕；内置屏幕不可用时（例如合盖外接），会回退到主显示器。硬件调光最低为 5%。如果显示器无法报告亮度，**Software dimming** 会在主显示器上显示一层鼠标可穿透的遮罩，将屏幕可见度最低降至 25%（遮罩不透明度最高为 75%）；它不会改变背光，并且可能出现在屏幕截图中。将亮度调回最高（默认向上滑；开启 **Reverse vertical swipes** 后向下滑）、暂停手势或退出应用都会清除遮罩。
- **音量**：作用于当前默认的 Core Audio 输出设备，并保持原有的静音状态。部分音量固定、不可调节的设备（例如某些 HDMI 输出）可能显示 **Unavailable**。
- **系统接口与隐私**：应用使用 macOS 的私有 MultitouchSupport、MediaRemote 与 DisplayServices 接口，系统更新可能导致这些接口失效。快捷键功能检查前台应用、当前焦点以及支持的浏览器中聚焦页面的网址，不读取输入内容，不保存浏览记录。触控和播放数据只在内存中处理；应用不包含统计分析，也不保存手势历史，唯一的网络访问是上文所述的手动更新检查。设置保存在本机的偏好设置中。

## 构建与测试

需要安装 Xcode 或 macOS 命令行工具。在仓库根目录执行：

```sh
Scripts/test.sh
Scripts/build.sh
open dist
```

`Scripts/test.sh` 会编译并运行 `Tests/main.swift`，覆盖原始触控帧解码、手势取消与方向、灵敏度、亮度/音量边界、角落方向判定、播放进度、随速度变化的逐触控板触觉反馈、登录项逻辑、版本号比较、Release 链接校验、更新结果判断、请求构造以及关于窗口的状态转换。`Scripts/build.sh` 会分别编译 `arm64` 与 `x86_64` 并合成通用二进制，生成应用图标，进行 ad-hoc 签名，验证解压后的签名，最后在 `dist/` 中输出 ZIP 和 SHA-256 校验文件。项目没有第三方依赖，版本号取自 `Info.plist`。

建议在真机上做一次冒烟测试：在 QQ 音乐和 Edge 中的哔哩哔哩分别测试上下边缘，确认播放器时间发生变化，再聚焦搜索框确认不触发快捷键，从中央滑向边缘，测试双指滚动；再检查暂停/恢复、关闭触觉反馈、隐藏菜单栏图标，以及重新打开应用后设置是否保留。打开关于窗口确认版本号，并点击 **Check for Updates…**。

向 `main` 推送包含 `Info.plist` 改动的提交，或在 `main` 分支上手动触发 **Package macOS app** 工作流时，会自动运行测试、构建，并在校验 ZIP 后创建 `v<版本号>` 的 GitHub Release，上传通用 ZIP 及对应的 SHA-256 文件。若该版本的 Release 已存在，重复发布步骤会失败，需要先处理已有 Release。

## 项目结构

```text
Sources/
  Gesture.swift      单指边缘手势状态机、映射与调节步进
  Trackpad.swift     触控板枚举、原始帧解码与按设备路由的触觉反馈
  Playback.swift     读取系统播放状态、合并进度请求并限制跳转范围
  PlayerShortcuts.swift  检查前台播放器、页面和输入焦点，发送快进或快退快捷键
  Levels.swift       通过 DisplayServices 和 Core Audio 调节亮度与音量
  Dimming.swift      硬件亮度不可用时的软件遮罩
  Settings.swift     设置界面、UserDefaults 持久化与屏幕提示
  LoginItem.swift    SMAppService 登录项管理
  About.swift        关于窗口、版本显示与更新检查界面
  Update.swift       版本号比较与 GitHub Release 查询
  main.swift         菜单栏图标、设置窗口与应用生命周期
Scripts/
  build.sh           双架构编译、签名、打包与校验
  test.sh            编译并运行测试
  Icon.swift         生成 AppIcon.icns
Tests/main.swift     手势、触觉路由、登录项与更新检测测试
Info.plist           版本号、Bundle 标识与最低系统版本
.github/workflows/   自动化测试、构建与发布
```
