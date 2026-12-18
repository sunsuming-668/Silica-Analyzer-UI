# 硅表测试界面

基于大彩 VisualTFT 的硅表串口屏测试工程，界面分辨率为 800 × 480。工程包含组态画面、Lua 脚本、图像和字库资源，以及虚拟串口屏运行文件。

## 主要功能

- 时序设置支持类型和参数下拉菜单、按秒输入起止时间和总时长、插入、连续删除、上移和下移。
- 70 个工程画面提供中英文界面。在操作页顶部点「语言」即可切换。
- 工程包含仪表设置、报警设置、数据记录和校准等画面。

## 打开与编译

1. 将仓库克隆到本地，或从 [Releases](https://github.com/sunsuming-668/Silica-Analyzer-UI/releases) 下载对应版本的工程压缩包。
2. 在 VisualTFT 中打开根目录的 \`Project.tftprj\`。
3. 编译工程后打开虚拟串口屏。也可用 VisualTFT 附带的 \`DCIOT.exe\` 打开 \`dciot_build\` 目录，查看随版本保存的构建结果。

\`main.lua\` 包含语言切换和时序交互逻辑。\`output/\` 保存编译输出，\`dciot_build/\` 保存虚拟屏运行资源。

## 版本记录

- [v2026.12.18.2](https://github.com/sunsuming-668/Silica-Analyzer-UI/releases/tag/v2026.12.18.2) 保存 13 个测试画面的翻页调整。

- [v2026.12.18.1](https://github.com/sunsuming-668/Silica-Analyzer-UI/releases/tag/v2026.12.18.1) 修复英文裁切并统一同类控件字号。
- [v2026.12.18](https://github.com/sunsuming-668/Silica-Analyzer-UI/releases/tag/v2026.12.18) 是首个 GitHub 归档版本。
- 每次发布使用新的版本号、Git 标签和工程压缩包。按版本下载时，请选择对应的 Release。
- 各版变更见 [CHANGELOG.md](CHANGELOG.md)。

## English

VisualTFT project for a silica analyzer test HMI. It includes bilingual screens, sequence configuration, and the resources needed to run the DCIOT simulator. Open \`Project.tftprj\` in VisualTFT to build the project.
