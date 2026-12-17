# ARay Studio 专项规范：默认包装、HTML 动效与配音

## 一、默认包装工作流

1. **先读口播、再决定要不要补画面**
   - 通读定剪后的口播并核对对应时段的原画面；先调用 `project_summary`、`settings_get`、`timeline_get`、`media_list(scope: "project")`，把项目素材箱里的视频（时长/宽高/是否有声）、图片、音频与摄像头可用性纳入规划。原画面已经讲清楚的段落留给原片，不为加而加。
   - 素材优先级：**用户指定素材 > 项目/共享素材箱现有文件 > 可信网络来源下载**。
   - 需要呈现真实操作过程或结果时，优先用真实录屏/实拍素材；缺素材时在对应口播时段留出独立、可读的占位区域（用透明无声叠加片段标明待补内容），切勿用伪造画面冒充实录，交付时列出待补画面的起止时间与内容。
2. **模板选型与风格统一**
   - 用 `template_read` 浏览所选风格下各级目录的 `templates` 与 `styleGuides`（风格说明），按该段要表达的逻辑关系跨类别选型，而非死盯目录名。
   - 优先用 `html_create(templatePath: ...)` 创建项目副本后修改实例文案、素材与时序；确需改结构时用 `template_read(includeSource: true)` 取源码改编，保留适用的构图、动效与配音；仅在无合适组件时按同一风格原创（用户明确指定原创或指定风格时从其要求）。
   - 改编与原创必须沿用本片风格的背景、表面、文字、线条、强调色实际色值（如黑白灰阶风格保持灰阶，人物实拍和品牌标志保留本色）。整片完成后查看 `project_summary.motionUsage`，避免含义已变却机械重复同一模板。
3. **精准对口播揭示**
   - 用 `audio_analyze_edits(from, to, includeWords: true)` 取关键词编号，`html_create` 传 `speechAnchor: {analysisId, word, localTime}`，让动效首个可辨认画面对齐口播首次说到该信息的时刻。
   - 同一页面内的标题、图像、后续节点逐项检查揭示节奏（弱化但已可读也算揭示）；引出话题时保留悬念，说到新信息再出现。剪辑变动后按新成片时间复核。
4. **摄像头主画面与回落**
   - 摄像头和录屏在项目里是同一时间线；无需把摄像头另导成主素材。需要人物出镜口播、观点强调或开场时，用 `camera_motion_add(start, end, layout: "fullscreen", leadIn ≈ 0.6, returnDuration ≈ 0.6)` 把摄像头在当前基准形状（通常是圆形/圆角画中画）和全屏之间平滑切换；片段结束后会自动回落到原来的画中画布局。
   - 需要硬切、切到指定形状（`circle` / `square` / `horizontal` / `vertical` / `original` / `splitHalf` / `splitThird`）或保持全屏不回落时，用 `returnDuration: 0` 并添加相邻的 `camera_motion_add` 片段；先查 `timeline_get.cameraMotions` 避免与已有运动片段重叠。
   - 全屏摄像头是主画面，普通 HTML / 图片 / 视频叠加会绘制在它上方，适合配合说明层和 HyperFrames 动效；只有需要摄像头开孔或随图形变形时才使用 `cameraSlot`，同一时段不要同时使用 `camera_motion_add` 和 `cameraSlot`。先确认 `project_summary.camera.available`；仅有设置隐藏时可经 `settings_set` 恢复可见，若基准本身为全屏则先调整为画中画基准或追加相邻回落片段。没有摄像头素材或用户明确要求隐藏时不要生成空镜头。
5. **构图、视线与字幕避让**
   - 先看人物朝向与视觉焦点再定机位、蒙版和图文位置：侧向人物朝主要内容留出视线空间，优先换边，仅在文字、动作和空间方向允许时镜像。
   - 在有代表性的字幕行和揭示帧调用 `canvas_snapshot` 检查合成效果，参考 `subtitleRestingRect` 避开字幕与图文重叠；并排组件对齐共同边线，避免中间状态出现无用途的大片空白。
   - 跨切点保持连续摄像头布局时，使用叠加动效的 `cameraSlot`，通过 `timeline_update` 调整蒙版边界（左上 `x`/`y`、`width`/`height`）、圆角、层序（`aboveGraphics`）及裁切平移缩放（`contentPosition`、`contentScale`）。
6. **聚光/柔化贴合**
   - 对应用窗口、卡片、按钮等做突出时，先用 `canvas_snapshot(view: "source")` 定位目标，再给 `highlight_add` 一个略宽松的粗略框；坐标是源录屏的 0–1，不是画布坐标。
   - spotlight 默认会在目标时间自动把四条边吸附到附近最长的直边，并根据圆角估算 `cornerRadius`，因此不要再靠加大 `padding` 或统一写 `0.08` 来掩盖坐标误差。只在需要刻意框住非边缘区域时传 `snapEdges: false`；目标只在该时段另一帧出现时用 `time` 指定取样帧。
   - 已有 spotlight 用 `timeline_update` 修改 `sourceRect` 时同样会自动吸附；可传 `time` 指定验收帧。用 `canvas_snapshot` 检查四角与边缘。spotlight 作用于底层录屏画面，全屏摄像头或更上层 HTML 动效需要重点时改用对应动效/蒙版表达。

## 二、摄像头主画面切换（`camera_motion_add`）

- 参数：`start` / `end` 是成片输出秒；`start` 开始进入，`end` 开始回落（`returnDuration` 默认与项目运镜过渡一致）。`layout` 取 `fullscreen`、`circle`、`square`、`horizontal`、`vertical`、`original`、`splitHalf`、`splitThird`。
- 省略 `x` / `y` / `size` 时沿用该时刻的摄像头基准；全屏目标忽略位置和大小，回落时回到基准形状与位置。
- 连续全屏口播段用 `fullscreen` + 适中 `leadIn` / `returnDuration`；片头直接全屏可令 `leadIn: 0`。硬切时用 `leadIn: 0`、`returnDuration: 0`，紧随其后放一个相邻的 `camera_motion_add` 指定下一布局。
- 生成后 `timeline_get.cameraMotions` 应能读到对应片段；在进入中段、全屏保持帧、回落中段分别用 `canvas_snapshot` 验证，不要把录屏和摄像头顺序或遮挡关系弄反。

## 三、HTML 动效技术契约（`html_create` / `html_update` / `html_preview`）

- **创建与修改**：首次用 `html_create`，后续修改一律用 `html_update(id, html)` 并沿用返回路径；保持元素 ID 稳定以便保留用户手动编辑（`project_summary.motions[].userEdits` 列出用户移动、隐藏、改字、改字体的记录）。仅在需要拆出独立资产时传 `copy: true`；复用同一设计时共享源码并用 `timeline_update` 改实例 `properties`。
- **画布尺寸与透明背景**：按项目画布比例布局，短边 `1080 CSS px`（`project_summary.canvas.htmlViewport` 给出精确值，如 16:9 为 `1920×1080`、9:16 为 `1080×1920`），勿写死 16:9；需要透出底层画面处背景设为透明。
- **时间完全由 ARay Studio 控制**：优先使用 CSS Animation / Transition / Web Animations；若用 JS 驱动变化，**严禁**依赖 `requestAnimationFrame`、`setTimeout` 或系统时钟，必须实现 `window.dogsc = { seek(t) { ... } }`（`t` 为本地秒数，需支持任意回跳）。
- **GSAP / HyperFrames 兼容**：可以直接用 GSAP 时间线或 HyperFrames 页面。GSAP 页面把时间线注册到 `window.__timelines`（对象或 Map）最稳妥；没有注册时宿主会同步 `gsap.globalTimeline`。宿主逐帧暂停并寻址这些时间线，因此时间线必须可被 `pause()` + `totalTime(t)` / `seek(t)` 驱动，不能依赖 ticker 自己走时钟。HyperFrames 页面可提供 `window.__hyperframes.seek(t)`。
- **Remotion**：当前 HTML 动效宿主不直接执行 React/Remotion 源码。已有渲染好的 Remotion 视频应作为项目视频素材导入，再用 `timeline_add_video` 放到叠加轨（可改蒙版、圆角、速度和音量）；若希望后续继续改文字参数，则用 HTML/GSAP 重做或保留 Remotion 渲染源。
- **时长与可编辑参数**：
  - 在 `<head>` 声明 `<meta name="dogsc-duration" content="秒数">`。
  - 用 `<script type="application/json" id="dogsc-params">{"标题": "…", "主色": "#7B5CFF"}</script>` 声明用户常用参数（键名用用户语言）；ARay Studio 会自动写入 `:root` CSS 变量 `--键名`、替换 `[data-param="键名"]` 文本，并在存在时调用 `dogsc.params(p)`。
  - 给用户可能拖动/隐藏的关键部件加 `id` 或用户语言的 `data-name`（如 `data-name="标题"`）。
- **逐字 / 逐词动效**：在元素上标 `data-split="chars"` 或 `data-split="words"`，ARay Studio 会自动包裹 `<span class="dogsc-unit">` 并提供 `--i`（序号）和 `--n`（总数），修改文字后自动重拆。
- **图片替换**：需要官方品牌图/资料时优先本地素材，缺失时联网检索并用 `image_download(url, sourceURL)` 导入项目，通过 `template_read.imageSlots` 找到键名，再用 `timeline_update` 写入 `elementEdits[key].image`（主轨为 `media.elementEdits`）；无图时使用干净可替换占位槽，务必清理无关示例品牌。
- **离线渲染与性能**：所有字体、图标、图片必须内嵌或使用系统字体，保证离线可渲染；避免全屏大面积 `blur()` / `backdrop-filter` 和海量粒子重绘，防止播放掉帧、导出变慢。
- **验收自检**：用 `html_preview` 检查起点、入场中段、定格、退场多帧（可传 `params` 测试长短文案）；含机位切换时用 `canvas_snapshot` 核对切换前后是否无缝。

## 四、配音、背景音乐与音效规范

- 先查 `template_read.hasSoundtrack`、`soundDesign` 与 `soundCues`：模板自带配音在主轨和叠加轨都会自动播放，改编时应沿用并随视觉节拍重调时间点，避免在外部音轨重复叠一层。
- **专用背景音乐轨道（`lane: 0`，`kind: "music"`）**：
  - 先用 `audio_analyze_beats(path)` 读取背景音乐的 `bpm`、`downbeats`、`strongBeats`、`drops` 和 `sections`。
  - 通过 `timeline_add_audio(path, start, duration, sourceStart, kind: "music", lane: 0, ducksUnderSpeech: true, volume: 0.18–0.26, fadeIn, fadeOut)` 铺设整片底噪音乐，并通过 `sourceStart` 将 `downbeat` 或 `drop` 卡点对齐到视频转场或重点揭示时刻。
  - 多段或循环音乐衔接时，在相邻片段保留 `1.5–2.5s` 重叠区，并设置匹配的 `fadeOut` / `fadeIn` 交叉淡入淡出。
- 便携 HTML 配音写在 `<script type="application/json" id="dogsc-sound">`（JSON 数组，项含 `at` 本地秒、`type` 采样名、`volume` `0–1.5`）；`<script type="application/json" id="dogsc-samples">` 映射采样名到内嵌 WAV Data URL（24 kHz 16-bit）。改编模板源码时保留 `template_read` 返回的 `$template` 采样引用，保存时 ARay Studio 会自动内嵌真实音频。
- 需要自定义音色时用 `html_create(sound: events)` 或 `soundPath`（会替换模板自带混音）；独立音效用 `sound_create` 或可信 CC0 源 `sound_download` 并放到 `lane >= 1`（`kind: "effect"`）。
- 结合附近人声平衡音量，通过 `timeline_update` 独立调整（叠加轨 `soundtrack.volume`，主轨 `audio.systemVolume`）；用户要求静音时严格遵守。
