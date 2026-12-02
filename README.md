# 奶蛙删除器 · macOS

在 Finder 中选择文件或文件夹，右键点「喂给奶蛙……」。奶蛙指认目标，你点击「确定」后，系统把已确认的项目移入废纸篓。

本版以本机的 1.36 为基线，保留原来的角色、动画、全部音效、确认界面、菜单栏和 Finder 入口。安装包继续使用原应用标识。素材是随源码构建的原始成品帧和 WAV，无需重新渲染、转码或下载。

## 在 Mac 上构建

需要 Xcode 或 Command Line Tools，以及 macOS 14 或更新的 SDK。

```sh
./scripts/test.sh
./scripts/build.sh
./scripts/verify-bundle.sh
```

产物位于 `dist/奶蛙删除器.app`，主应用和 Finder 扩展均为 Universal 2，最低部署目标 macOS 14.0。它与本机旧版使用相同的应用和扩展标识，试运行前请先退出旧版。

### macOS 从源码安装

安装 Apple Command Line Tools（缺少时运行 `xcode-select --install`），下载或克隆源码后，在项目目录执行上方三条命令。若已运行奶蛙，先用原应用的菜单栏入口退出，再将 `dist/奶蛙删除器.app` 拖到「应用程序」并打开。若 Finder 右键未出现入口，在奶蛙菜单栏选择「Finder 右键扩展设置…」，在系统设置启用扩展。「服务」菜单也可以召唤。

此构建使用本地临时签名。macOS 公证下载包将在具备 Developer ID 签名条件后提供。

## 使用

- 菜单栏的「播放动画预览」可以完整播放一遍，预览不会操作真实文件。同一菜单可开关音效。
- 菜单栏的「Finder 右键扩展设置…」可打开系统扩展管理。在 Finder 中也可用右键「服务」里的「喂给奶蛙……」。
- macOS 可能在初次访问桌面、文稿或下载目录时询问权限。取消会结束动画。成功移入系统废纸篓后，可通过 Finder 的「放回原处」恢复。

[隐私](PRIVACY.md) · [安全](SECURITY.md) · [发布与验收](RELEASE.md)

## 兼容性与验证范围

| 平台 | 构建目标 | 已验证与未实测 |
| --- | --- | --- |
| macOS | 14.0 起，Apple 芯片与 Intel | 在 Apple 芯片 macOS 27.2.1 验证了取消、系统废纸篓和还原。macOS 14、Intel 和 Finder 右键端到端未实测。当前通过源码安装。 |
| Windows | Windows 11 25H2，x64 | 在 Parallels 的 Windows 11 ARM64 中以 x64 模拟验证了安装、卸载、系统回收和还原，以及桌面文件夹从经典右键菜单触发动画。1.36.6 在该虚拟机复测了目标图标和名称的留白。原生 x64 桌面交互及更早的 Windows 版本尚未实测。 |
| Ubuntu | 24.04、26.04 LTS GNOME，x64 | 24.04 与 26.04 均通过安装、卸载、GTK 动画预览、首次指引及 Nautilus 菜单回调的自动化测试。完整 GNOME 桌面右键显示、Wayland 交互及回收还原仍待实测。 |

### 从右键找到奶蛙

安装 1.36.6 后，按下表找到「喂给奶蛙……」。系统自带的「删除」照常工作。

| 系统 | 操作路径 | 重新打开指引 |
| --- | --- | --- |
| macOS | Finder 右键 →「喂给奶蛙……」。没有显示时，在菜单栏启用 Finder 扩展，或查看右键「服务」。 | 奶蛙菜单栏 →「使用说明」 |
| Windows 11 | 先运行解包后的 `Install.cmd`，再右键 →「显示更多选项」→「喂给奶蛙……」。也可用经典菜单的「发送到」→「喂给奶蛙」。 | 双击同包的 `Open Naiwa.cmd` →「使用说明」 |
| Ubuntu GNOME | 「文件」（Nautilus）右键 →「喂给奶蛙……」。初次安装后重启 Nautilus。 | 从应用列表打开奶蛙 →「使用说明」 |

选择「喂给奶蛙……」会触发动画。系统自带的「删除」照常工作。详细记录见 [发布与验收](RELEASE.md)。

Windows 开发构建使用 .NET 10 SDK。发布到固定目录后，运行 `platforms/windows/install-menu.ps1 -Executable <Naiwa.exe 的完整路径>` 创建当前用户的发送到快捷方式。移除入口时，从 `shell:sendto` 中移除「喂给奶蛙」快捷方式。

```powershell
dotnet publish platforms/windows/Naiwa.csproj -c Release -r win-x64 --self-contained
```

Ubuntu 安装 `python3-gi`、`gir1.2-gtk-4.0` 和 `python3-nautilus` 后运行 `platforms/linux/install-menu.sh`，重启 Nautilus。运行 `/usr/bin/python3 platforms/linux/naiwa.py` 可单独打开预览。移除入口时，移除用户扩展目录下的 `naiwa_menu.py` 后重启 Nautilus。Ubuntu 在独立窗口内播放动画。Windows 在桌面上播放；定位不到目标时，确认前只展示确认框。

## 源码许可与素材

自有源码和文档在项目有权授权的范围内采用 [MIT](LICENSE)。
奶蛙原版角色、动画与音效的来源、适用条款及待确认范围见 [素材来源与使用范围](Assets/README.md)。本项目为非官方作品。

从本仓库的 [GitHub Releases](https://github.com/shanzhubibi/naiwa-trash-deleter/releases) 获取下载附件，并与该发行随附的 SHA-256 比对。报告安全问题前请阅读 [安全说明](SECURITY.md)。

Windows 下载归档可用 `python3 platforms/windows/package.py <publish 目录> dist` 生成。完整解包后双击 `Install.cmd` 为当前用户安装，用同包的 `Uninstall.cmd` 卸载。Linux 安装包可在 Ubuntu 运行 `platforms/linux/package.sh` 生成。

在 Ubuntu 使用 `sudo apt install ./naiwa-trash-deleter_1.36.6_all.deb` 安装，重开 Nautilus 后可使用右键入口。验证下载文件时使用随包 SHA-256 清单。
