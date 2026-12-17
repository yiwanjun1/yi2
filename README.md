# yi2

yi2 是一款 macOS 设计工具。输入产品和页面描述后，可以生成设计系统、预览页面并导出设计文档。也可以按领域或技术栈查询设计和实现规范。

## 直接安装

在 [Releases](https://github.com/yiwanjun1/yi2/releases) 下载通用版 DMG。打开镜像，把 yi2 拖到 Applications，推出镜像后从「应用程序」打开。支持 macOS 13 及以上版本的 Apple 芯片和 Intel Mac，安装包已包含所需的 Python 运行时。首次打开前请阅读[安装说明](desktop-app/INSTALL.txt)，了解本地签名与 Apple 公证的情况。

## 在本机构建

使用 macOS 13 或更高版本，安装 Xcode 命令行工具，并准备 Python 3.10 或更高版本。本次发布使用 Swift 6.3.3 和 CPython 3.13.17。

在仓库根目录运行以下命令。

```sh
./desktop-app/build.sh
open desktop-app/dist/yi2.app
```

构建脚本会为当前 Mac 的处理器架构编译应用，并将引擎脚本和数据打包进应用。Python 解释器由本机提供。如需指定解释器，可将环境变量 `UIPRO_PYTHON` 设为可执行文件的绝对路径。

## 制作通用版 DMG

从 [Python 3.13.17 官网](https://www.python.org/downloads/release/python-31317/) 下载 macOS 安装包，保存在「下载」目录。打包脚本会验证 SHA-256 和软件包签名，解包提取所需文件，无需运行 Python 安装器。

```sh
YI2_UNIVERSAL=1 YI2_DIST_DIR="$PWD/desktop-app/.build/universal" ./desktop-app/build.sh
./desktop-app/package-dmg.sh desktop-app/.build/universal/yi2.app ~/Downloads/python-3.13.17-macos11.pkg
```

DMG 和 SHA-256 校验文件生成在 `desktop-app/dist/`。应用内的 Python 运行时仅供设计引擎使用，保留的标准库模块和动态扩展见打包脚本，许可证位于 `yi2.app/Contents/Resources/Python/LICENSE.txt`。脚本使用本地签名，未进行 Apple 公证。

## 源码与依赖

- [desktop-app](desktop-app/) 包含 Swift 源码、图标生成器和构建脚本。
- [repo/src/ui-ux-pro-max](repo/src/ui-ux-pro-max/) 包含构建所需的 Python 脚本和设计数据，取自 [UI UX Pro Max 的 9b553f6 版本](https://github.com/nextlevelbuilder/ui-ux-pro-max-skill/tree/9b553f6f9ae69c4fa6d9cbeccc97f96d4c229d87/src/ui-ux-pro-max)。上游项目采用 [MIT 许可证](repo/LICENSE)，数据来源与许可信息保留在 [data](repo/src/ui-ux-pro-max/data/) 目录中。
