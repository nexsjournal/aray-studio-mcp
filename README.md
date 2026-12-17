# ARay Studio MCP

ARay Studio 的公开 MCP 客户端与编辑规范。它提供一个标准 stdio MCP Server（`dogsc-mcp`），让 Codex、Claude Code、Antigravity CLI、OpenCode 以及其他兼容 MCP 的 Agent 读取并编辑当前在 ARay Studio 中打开的项目。

> 这个仓库只包含 MCP 客户端、工具 Schema、Skill 文档和安装脚本，不包含 ARay Studio 私有 App 源码。`dogsc-mcp` 是连接器，不是独立剪辑引擎；实际时间线、渲染、项目存储和撤销都在已安装的 ARay Studio 中完成。

## 能力

- **标准 MCP**：实现 `initialize`、`ping`、`tools/list`、`tools/call` 和 `notifications/cancelled`。
- **38 个工具**：覆盖项目读取、素材导入、时间线剪辑、口播分析、字幕、运镜、HTML 动效、音频与设置。
- **本地桥接**：从 `~/Library/Application Support/DogSC/agent-bridge.json` 读取 ARay Studio 正在运行的本地桥接端口与临时 token，只连接 `127.0.0.1`。
- **兼容既有名称**：Server 名仍为 `dogsc`，可执行文件仍为 `dogsc-mcp`，已有配置无需迁移。
- **内置编辑规范**：MCP 初始化说明会携带 `dogsc-editor` 核心 Skill，专项规范通过 `app_help` 按需读取。

## 要求

- macOS 14 或更高版本
- Apple Silicon
- 已安装 ARay Studio v0.4.0（或支持 MCP 的后续版本）
- 使用时要先启动 ARay Studio，并打开一个项目
- 仅从源码构建时需要 Xcode 16+ / Swift 6

## 推荐：在 ARay Studio 内一键连接

1. 打开 ARay Studio，并打开需要编辑的项目。
2. 进入 **设置 → AI → 在其他工具中使用**。
3. 为 Claude Code、Codex、Antigravity CLI 或 OpenCode 点击连接。
4. 回到外部 Agent，直接说明要查看或修改什么。

ARay Studio 会写入该工具的用户级 MCP 配置，并在支持 Skill 的客户端安装 `dogsc-editor`。Codex 会同时写入 `tool_timeout_sec = 900`，避免转写、动效渲染或导出被默认 60 秒超时中断。

## 其他 MCP 客户端

在 ARay Studio 的同一设置页点击“复制 MCP 配置”，即可得到本机绝对路径。通用 JSON 格式如下：

```json
{
  "mcpServers": {
    "dogsc": {
      "command": "/Users/your-name/Library/Application Support/DogSC/bin/dogsc-mcp",
      "args": []
    }
  }
}
```

`~` 不会在所有 MCP 客户端的 `command` 字段中展开。可以运行下面的命令取得绝对路径，再替换示例中的 `/Users/your-name/...`：

```sh
echo "$HOME/Library/Application Support/DogSC/bin/dogsc-mcp"
```

Codex 的 `~/.codex/config.toml`：

```toml
[mcp_servers.dogsc]
command = "/Users/your-name/Library/Application Support/DogSC/bin/dogsc-mcp"
args = []
tool_timeout_sec = 900
```

OpenCode 使用 `mcp` 根键并把 `command` 写成数组：

```json
{
  "mcp": {
    "dogsc": {
      "type": "local",
      "command": ["/Users/your-name/Library/Application Support/DogSC/bin/dogsc-mcp"],
      "enabled": true,
      "timeout": 900000
    }
  }
}
```

## 从源码构建与安装

```sh
git clone https://github.com/nexsjournal/aray-studio-mcp.git
cd aray-studio-mcp
bash scripts/install.sh
```

脚本会构建 release 版 `dogsc-mcp`，并安装到：

```text
~/Library/Application Support/ARayStudioMCP/
├── bin/dogsc-mcp
└── Resources/Agent/
```

安装完成后，将脚本输出的绝对路径填入 MCP 配置。也可以只构建而不安装：

```sh
swift build -c release --product dogsc-mcp
```

## 工具范围

| 类别 | 工具 |
| --- | --- |
| 项目与素材 | `project_summary`, `media_list`, `media_import`, `image_download`, `sound_download` |
| 时间线 | `timeline_get`, `timeline_inspect`, `timeline_update`, `timeline_cut`, `timeline_remove`, `timeline_insert_black`, `timeline_add_video`, `timeline_add_audio`, `timeline_add_sticker` |
| 语音与字幕 | `audio_transcribe`, `audio_analyze_edits`, `audio_analyze_beats`, `audio_export`, `subtitles_get`, `subtitles_set`, `subtitles_update_text`, `subtitles_style`, `subtitles_set_from_words`, `subtitles_align_to_speech` |
| 运镜与标注 | `pointer_events`, `zoom_add`, `motion3d_add`, `camera_motion_add`, `highlight_add`, `canvas_snapshot` |
| 动效与声音 | `template_read`, `html_create`, `html_update`, `html_preview`, `sound_create` |
| 设置与帮助 | `settings_get`, `settings_set`, `app_help` |

完整参数与说明以 MCP `tools/list` 返回的 Schema 为准。口播剪辑、字幕、动效包装分别提供专项规范；客户端可在初始化后直接调用 `app_help` 获取。

## 示例请求

- “读取这个项目，按原始音频边界去掉口误、重说、无意义填充词和多余停顿，保留最后一遍完整表达。”
- “先完成口播定剪，再生成中英双语字幕，只修同音错字和专有名词。”
- “读取当前时间线，在三个关键词处添加说明层，并让背景音乐卡住转场。”
- “给我看 3 秒和 12 秒的合成画面，再调整该处聚光框。”

在 `open project` 前，所有编辑工具都会返回未打开项目错误。每轮 Agent 对话的修改在 ARay Studio 中合并为一步撤销。

## 安全与隐私

- MCP 只通过 `127.0.0.1` 本地回环地址通信，不启动公网监听端口。
- `agent-bridge.json` 中的 token 由运行中的 ARay Studio 生成，每次运行不同。
- 项目、素材和渲染默认留在本机；外部 Agent 或 API 如何处理请求内容，取决于你选择的工具及其配置。
- 重要项目建议先保留副本，再交给外部 Agent 批量修改。

## 相关链接

- [ARay Studio 官网](https://araystudio.cc/)
- [使用文档](https://araystudio.cc/docs/)
- [版本更新](https://araystudio.cc/changelog/)
- [正式版下载](https://github.com/nexsjournal/aray-studio-site/releases/latest)

## License

[MIT](LICENSE)
