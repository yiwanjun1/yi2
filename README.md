# yi2

yi2 是一款 macOS 设计工具。输入产品和页面描述后，可以生成设计系统、预览页面并导出设计文档。也可以按领域或技术栈查询设计和实现规范。

## 在本机构建

使用 macOS 13 或更高版本，安装 Xcode 命令行工具，并准备 Python 3.10 或更高版本。本次构建使用 Swift 6.3.3，引擎测试使用 Python 3.12。

在仓库根目录运行以下命令。

```sh
./desktop-app/build.sh
open desktop-app/dist/yi2.app
```

构建脚本会为当前 Mac 的处理器架构编译应用，并将引擎脚本和数据打包进应用。Python 解释器由本机提供。如需指定解释器，可将环境变量 `UIPRO_PYTHON` 设为可执行文件的绝对路径。

## 源码与依赖

- [desktop-app](desktop-app/) 包含 Swift 源码、图标生成器和构建脚本。
- [repo/src/ui-ux-pro-max](repo/src/ui-ux-pro-max/) 包含构建所需的 Python 脚本和设计数据，取自 [UI UX Pro Max 的 9b553f6 版本](https://github.com/nextlevelbuilder/ui-ux-pro-max-skill/tree/9b553f6f9ae69c4fa6d9cbeccc97f96d4c229d87/src/ui-ux-pro-max)。上游项目采用 [MIT 许可证](repo/LICENSE)，数据来源与许可信息保留在 [data](repo/src/ui-ux-pro-max/data/) 目录中。
