# 发布与验收

## 构建核验

应用和 Finder 扩展均包含 arm64 与 x86_64，最低部署目标 macOS 14.0。脚本检查实际 Mach-O 最低版本、签名完整性和隐私清单，并逐文件核验 1.36 基线的全部 491 张 PNG、9 个 WAV 和素材来源说明。素材校验值在 `Assets/SHA256SUMS`。

GitHub Actions 配置在 macOS 15 和 26 的 Apple 芯片与 Intel 运行器构建和测试，推送前这里的 CI 结果仍为空。托管矩阵不覆盖 macOS 14。最低版本和 Intel 的 Finder 图形操作仍需在真机或虚拟机上验证。

## 实机验收

使用专用测试文件验证 Finder 右键直达入口和「服务」入口、文件与目录的单选和多选、取消、同名替换、权限拒绝、部分失败以及废纸篓「放回原处」。在桌面和 Finder 图标与列表视图检查动画位置，在多屏和 Retina 上检查显示，试听原音效并切换菜单栏音效设置。

## 打包

开发构建使用临时签名。公开下载包使用自己的 Developer ID Application 签名，完成 Apple 公证并绑定票据后再打包。以下命令通过钥匙串中的 notarytool 配置授权公证操作。

```sh
SIGN_IDENTITY='Developer ID Application: YOUR TEAM (TEAMID)' ./scripts/build.sh
./scripts/verify-bundle.sh
ditto -c -k --keepParent 'dist/奶蛙删除器.app' dist/for-notary.zip
xcrun notarytool submit dist/for-notary.zip --keychain-profile YOUR_PROFILE --wait
xcrun stapler staple 'dist/奶蛙删除器.app'
./scripts/package-release.sh
```

打包脚本核验 Developer ID、公证票据和 Gatekeeper，生成 ZIP 与 SHA-256 文件。下载测试时用干净的 Mac 打开下载所得的 ZIP，并验证 Finder 扩展。

## Windows 和 Ubuntu 首发验收

- Windows 在目标版本实机用 `dotnet publish` 构建 x64，安装当前用户的「发送到」入口。验证多选参数、权限拒绝、取消、回收站禁用、超出回收容量和「还原」。检查无法回收时文件留在原处。
- Ubuntu 24.04 与 26.04 分别运行 `platforms/linux/package.sh` 构建同一份 `.deb`，在干净的 GNOME 会话安装、重启 Nautilus，再验证右键入口、Wayland 动画、系统废纸篓和还原。卸载后检查菜单消失。
- 将首发实测范围和未验证项写入 README，审阅公开清单并取得确认后，创建 `naiwa-trash-deleter` 公开仓库，首次推送和打标签。源码先公开。Windows 和 Ubuntu 下载候选包随后作为预发行附件提供，并附 SHA-256。macOS 提供源码安装，公证包待具备签名条件后制作。

## 1.36 下载候选

- Windows x64 候选为 `Naiwa-1.36-windows-x64.zip`。随包提供当前用户安装和卸载入口。交叉构建、ZIP 解包和内嵌原版素材校验通过。Windows ARM64 虚拟机以 x64 模拟运行了完整的合成动画自检并正常退出。目标 x64 桌面的安装、卸载及资源管理器验收仍待完成。
- Ubuntu 候选为 `naiwa-trash-deleter_1.36_all.deb`。归档结构、文件权限、Nautilus 脚本语法和原版素材已核对。Ubuntu 24.04 与 26.04 GNOME 上的包依赖解析、安装、卸载和废纸篓行为仍待验证。
- macOS 首发提供源码安装说明。已验证主应用和扩展的双架构及最低系统版本。公开公证包留到 Developer ID Application 可用后制作。
- 首发以现有实测证据为准，未验证的目标系统和文件管理器行为已在 README 标注。发布时核对下载附件和对应 SHA-256，公开仓库的 CI 需另行验证。

Windows 和 Ubuntu 的 CI 现在会运行无真实文件的完整动画自检。Ubuntu 自检用虚拟显示，实际 GNOME Wayland 和 Nautilus 交互仍按实机清单验收。

## 本机与 Parallels 补充验收

- 本机 Apple 芯片 macOS 27.2.1 已通过真实系统回收 API 测试。验收程序将自己生成的文件移入废纸篓，按 API 返回路径还原并逐字核对内容，未启动第二个奶蛙。Finder 菜单和「放回原处」图形操作仍待验证。
- Windows 11 ARM64 虚拟机使用 x64 模拟执行了应用的真实 Shell 回收流程。首次运行发现回收接口的对象封送导致崩溃，已修正为传递系统返回的原始 IShellItem 接口指针。复测在系统回收站找到专用文件，经 Shell 还原后内容完全一致。安装、菜单和原生 x64 桌面验收仍待完成。
- 回归命令和测试源码见 [平台回收验收](tests/platform-acceptance/README.md)。现有 Parallels 没有 Ubuntu GNOME 虚拟机，两个 Ubuntu 目标版本的实机验收仍待完成。

### 交互与安装补充结果

- macOS 27.2.1 Apple 芯片。使用隔离 AppKit 测试包将一个专用文件交给服务处理器，真实确认窗出现后调用「取消」按钮。确认场景关闭，原文件内容不变。Finder 右键扩展和系统「服务」注册路径仍未端到端验证。
- Windows 11 ARM64 Parallels，应用和验收程序经 x64 模拟运行。当前用户交互会话通过隔离安装、中文 Windows Shell 快捷方式目标核对、卸载、系统回收与还原。另用实际发布构建打开带文件参数的界面，关闭后原文件未变。真实资源管理器右键菜单和原生 x64 桌面仍待验收。
- 现有 Parallels 只有 Windows 11 虚拟机，也未从该虚拟机发现可用的 WSL 发行版。Ubuntu 24.04 和 26.04 GNOME 的安装包在目标环境中尚未执行。macOS 14 和 Intel 缺少目标系统或硬件。

## 素材使用范围核对

发起新一轮公开分发前，按[素材来源与使用范围](Assets/README.md)核对最终附件里的角色、动画和录音。对再分发范围仍待确认的第三方素材，先取得对应权利人的确认，再将这些素材装入新的公开附件。保留随版本生效的来源和作者要求。测试及发布记录请勿附上私下授权文件或个人信息。

## 右键入口验收

Windows ZIP 安装后，在 Windows 11 测试「显示更多选项」和「发送到」两个入口；卸载后确认两处均已移除。macOS 检查 Finder 扩展，Ubuntu GNOME 检查 Nautilus 扩展。Windows 在安装确认页显示指引，Ubuntu 在命令行安装结束时打印指引，并在首次打开应用时先显示说明。macOS 首次普通打开时显示说明。三端均可从「使用说明」再次打开。
