# ARay Studio 专项规范：默认包装、HTML 动效与配音

## 一、默认包装工作流

1. **先读口播、再决定要不要补画面**
   - 通读定剪后的口播并核对对应时段的原画面；先调用 `project_summary`、`settings_get`、`timeline_get`、`media_list(scope: "project")`，把项目素材箱里的视频（时长/宽高/是否有声）、图片、音频与摄像头可用性纳入规划。原画面已经讲清楚的段落留给原片，不为加而加。
   - **已执行 AI 精剪时，沿用剪后时间轴。** 先读 `timeline_get.speechCleanupPending`、`speechCleanupApplied` 和 `visualSuggestions`。任一为 true 时沿用当前时间轴，待剪项由用户点应用。按建议核对录屏和口播位置，保留主轨切点、顺序和速度。未精剪时阅读全部 `audio_analyze_edits` 证据：删除片头/段间/片尾的长无口播准备段（夹杂鼠标点击或界面声时用 `ranges` 合并处理）、口水词、无意义停顿、口头禅和重复试说；语义重复但措辞略变时按完整、正确、卡顿和上下文选最好的一遍。若后段有更强开场或更顺的承接，可用 `timeline_move` 做有明确叙事收益的结构调整；列举和重复操作可在不损信息时调到约 `1.25–1.5×`。粗剪后再做画面包装，不随意打乱事实顺序。
   - 素材优先级：**用户指定素材 > 项目/共享素材箱现有文件 > 可信网络来源下载**。
   - 先检查主轨与摄像头是否已经变速。非 1× 时以当前主轨时间轴和源时间映射为准，确认字幕、画面叠层、音轨、运镜与转场没有超出节目时长或偏离口播切点；如有错位，先重排、修剪或调整这些依赖轨，再执行新的包装，不要擅自把主轨或摄像头恢复成 1×。关联摄像头跟随主轨变速，分离摄像头保持独立。
   - 需要呈现真实操作过程或结果时，优先用真实录屏/实拍素材；缺素材时在对应口播时段留出独立、可读的占位区域（用透明无声叠加片段标明待补内容），切勿用伪造画面冒充实录，交付时列出待补画面的起止时间与内容。
2. **模板选型与风格统一**
   - 普通透明说明叠层优先用 `html_create` 的内置风格化参数，不要每次都重写一套雷同 HTML：同一轮包装沿用全片选定的 `style`（`paperCut` 剪纸/传统工艺、`report` 科技/流程/规范、`editorial` 文章/观点/人物故事、`brand` 品牌发布/片头收束）和 `layout`（`keyword`/`note`/`steps`/`compare`/`metric`/`quote`），再传 `title`、必要的 `subtitle`/`items`/`value`/`delta`/`columns`、`speechAnchor` 与取自当前画面或品牌的 `accent`。
   - 同一视频使用连贯的配色与字体，根据表达需要切换版式。可在 `project_summary.motions[].overlay` 查看现有内置叠层的 `style`/`layout`/`side`。只有 4 种风格与 6 种版式确实无法表达，或需要复用已有模板/配音时，才用 `html_create(templatePath: ...)` 或自写 `html`；使用模板时沿用适用构图、动效与配音，确需改结构时用 `template_read(includeSource: true)`。
   - 需要复用项目已有组件或自带配音时，用 `template_read` 浏览所选风格下各级目录的 `templates` 与 `styleGuides`（风格说明），按该段要表达的逻辑关系跨类别选型，而非死盯目录名；模板若与当前内容或画面风格不合，改用内置风格或按同一风格原创（用户明确指定原创或指定风格时从其要求）。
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
   - 依据 visualSuggestions 的 side、vertical 和 ink 核对留白与亮度。浅色场景用 dark，深色场景用 light。短词、透明抠图和手绘线条直接出现，禁用通用底卡、黑幕和白色投影。纯人像口播多安排画外解释与关键词，人物转头、手势时避让。实录点击优先跟焦。
   - 普通透明 HTML / 视频浮层与画中画摄像头相交时，合成器会自动把摄像头水平平滑移到另一侧并避开整块内容；不要为此隐藏摄像头或强行套用 `cameraSlot`。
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
- **内置风格化叠层（默认优先）**：传 `style` + `layout` + `title`，不传 `html`/`templatePath`，只允许 `placement: "overlay"`；可选 `side`（`left`/`center`/`right`）、`accent`（`#RRGGBB`）、`subtitle`、`items`（`label` + 可选 `detail`/`group`）、`value`、`delta`、`columns`、`duration`（1.2–8 秒，默认 3.2 秒）。该模式生成透明背景、可编辑参数与可回跳 `window.dogsc.seek(t)` 的页面，比现场编写 HTML 更快、更稳定，全片沿用同一风格，版式根据原话变化。`keyword` 可配 0–3 个短标签，`note` 1–4 项，`steps` 2–4 步，`compare` 至少 2 项（`group: "left"/"right"` 或均分），`metric` 必须传真实 `value`，`quote` 用长标题作引语。未传 `side` 时会根据摄像头基准自动避让；显式传入时按用户意图。
- **画布尺寸与透明背景**：按项目画布比例布局，短边 `1080 CSS px`（`project_summary.canvas.htmlViewport` 给出精确值，如 16:9 为 `1920×1080`、9:16 为 `1080×1920`），勿写死 16:9；需要透出底层画面处背景设为透明。
- **时间完全由 ARay Studio 控制**：优先使用 CSS Animation / Transition / Web Animations；若用 JS 驱动变化，**严禁**依赖 `requestAnimationFrame`、`setTimeout` 或系统时钟，必须实现 `window.dogsc = { seek(t) { ... } }`（`t` 为本地秒数，需支持任意回跳）。
- **GSAP / HyperFrames 兼容**：可以直接用 GSAP 时间线或 HyperFrames 页面。GSAP 页面把时间线注册到 `window.__timelines`（对象或 Map）最稳妥；没有注册时宿主会同步 `gsap.globalTimeline`。宿主逐帧暂停并寻址这些时间线，因此时间线必须可被 `pause()` + `totalTime(t)` / `seek(t)` 驱动，不能依赖 ticker 自己走时钟。HyperFrames 页面可提供 `window.__hyperframes.seek(t)`。
- **Remotion**：当前 HTML 动效宿主不直接执行 React/Remotion 源码。已有渲染好的 Remotion 视频应作为项目视频素材导入，再用 `timeline_add_video` 放到叠加轨（可改蒙版、圆角、速度和音量）；若希望后续继续改文字参数，则用 HTML/GSAP 重做或保留 Remotion 渲染源。
- **时长与可编辑参数**：
  - 在 `<head>` 声明 `<meta name="dogsc-duration" content="秒数">`。
  - 用 `<script type="application/json" id="dogsc-params">{"标题": "…", "主色": "#7B5CFF"}</script>` 声明用户常用参数（键名用用户语言）；ARay Studio 会自动写入 `:root` CSS 变量 `--键名`、替换 `[data-param="键名"]` 文本，并在存在时调用 `dogsc.params(p)`。
  - 给用户可能拖动/隐藏的关键部件加 `id` 或用户语言的 `data-name`（如 `data-name="标题"`）。
- **逐字 / 逐词动效**：在元素上标 `data-split="chars"` 或 `data-split="words"`，ARay Studio 会自动包裹 `<span class="dogsc-unit">` 并提供 `--i`（序号）和 `--n`（总数），修改文字后自动重拆。
- **图片替换**：需要官方品牌图/资料时优先本地素材，缺失时联网检索并用 `image_download(url, sourceURL)` 导入项目，通过 `template_read.imageSlots` 找到键名，再用 `timeline_update` 写入 `elementEdits[key].image`（主轨为 `media.elementEdits`）；缺图时先用 image_search 选图，或向 html_create、code_video_create 直接传简短的公开主题 imageQuery，检索无匹配时绘制概念本身。不要上传口播全文和私密信息。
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

## 五、动效叙事与质量（参考 Oil Video）

- 以下原则参考 MIT 开源项目 `oil-oil/oil-video` 的公开创作方法，只借用叙事与动效标准，不引入其 Node/Chrome/FFmpeg 运行时依赖。
- **每一屏只讲一件事。** 先找观众第一眼会追问的“主角”：真实界面、截图、人物、数字、波形、纸条或关键词；围绕它做主要变化，旁边只留 2–3 个跟随变化的辅助元素。不要生成一堆等权重卡片。
- **动作从进行中开始。** 首帧不是空白待机，第一秒内至少发生一次能说明主题的大变化；关键变化时靠近放大，讲完退回，最后停在结果上给足阅读时间。
- **连续关系优先于逐个弹入。** 同一对象、颜色或位置从一个信息点延续到下一个，用推近、移动、变形、连线或 match cut 带出因果关系；避免每个短语都机械地 fade/pop，避免一屏结束直接清空再重来。
- **文字只写画面自己说不出的信息。** 主标题短而具体，不把口播稿整段搬上屏；动画重点落在真实素材或真实数字上，而不是无意义装饰。
- **动效有加速、减速与跟随。** 同一组元素按原因先后出现，关键接触时刻再配短促音效；阴影、描边、位移遵守同一运动方向。减少匀速线性运动、随机漂浮和无来源粒子。
- **完成前用画面自查。** 看首帧、主要变化帧、稳定阅读帧和尾帧：是否有一个清楚主角、第一秒是否发生有效变化、文字是否过小、元素是否互挡、结尾是否停稳。只修真正影响理解、节奏或遮挡的问题。

## 六、全屏 Motion Graphics

- AI 包装默认启用全屏动效，用户可在本次包装选项里关闭。开启时用 `code_video_create` 消化适合全屏表达的建议；关闭时保留原录屏与普通叠层。
- 代码视频只用于真实录屏、摄像头和已有素材讲不清楚的单个结论、2–4 步流程、对比、关系图、真实数据变化或真实产品界面。按分镜中的全屏动效数量安排；每段 2.5–6 秒，最长 8 秒。
- 全屏风格共四种。paperCut 纸贴科普用绿白剪贴与实物照片，report 蜡笔推演按口播画出图形与连线，brand 霓虹动排用点阵和立体曲线带出短标题，editorial 撕纸杂志用橙黑撕边与实拍照片。优先用素材库和真实录屏，对具体物体或需要反应图的幽默瞬间主动找图。
- 全片沿用用户指定的风格或 `timeline_get.packagingStyle` 以及工具实际回传的 style。先读完整文案，逐段核对定剪时间、当句、前后句和 `canvas_snapshot(view: "source")` 返回的实录。代词和简略结论要追溯到片中具体案例，直接看得懂的操作保留实录。
- 首轮逐镜头确定「本句要讲什么、具体对象、初始状态、动作、结果、关键词时刻」。原理、术语、步骤、因果和对比用 `code_video_create(name, start, duration, structure, style, html)` 各自编写独立场景，同轮可连续创建多段。每段只讲一件事。保留真实数据、名称、方向、先后顺序和变化幅度。
- 例如讲视差，画同一视窗内近快远慢的风景。讲术语，把片中具体描述与名称逐条配对。讲玻璃，让滚动内容经过局部模糊的导航栏。讲填充，对比同图拉伸与等比裁切。讲反复试错，展示控件多次调参和一次选对的结果。其他主题从本片口播和画面推演，避免照搬例子。
- 风格统一在字、色和材质。布局、主体和运动随内容变化，让输入、滑入、翻转、揭示、停顿服务讲解。用固定时间函数控制变化，这样回跳和导出都能重现同一帧。底部给字幕留白。
- 参数模板适用于有实值的 `data`（1–6 行，各项含 label 和真实 value），或有匹配图片的 `product`（1–6 个要点）、`statement`。界面展示用对应操作帧的 mediaPath。其他演示直接写 html，structure 标明语义。
- 仅在图像确实能解释概念时使用配图，可传透明 PNG 的 decorPaths。
- **按生图能力选择素材**：先看 `project_summary.capabilities.imageGeneration.configured`。若为 `true` 且当前会话确实提供可调用的生图工具，可为难以用通用贴画表达的特定主题先生成透明 PNG，再通过 `code_video_create.decorPaths` 嵌入；若没有实际生图工具，不要声称已经生成。没有配置生图模型时仍可用 image_search 检索照片、反应图，和代码图形配合；用户明确需要专属贴画时，再提醒其到 AI 设置配置生图模型和 API Key。
- 每段自包含 `html` 必须声明 `dogsc-duration`、实现可回跳的 `window.dogsc.seek(t)` 或兼容时间线，不访问网络、不加载音视频、不依赖 timers、系统时钟或随机数；自写 HTML 需自行内嵌装饰贴画，`decor`/`decorPaths` 只作用于内置模板。
- 代码视频自动接管该时段的底层画面，并自动加入一条克制的音效；不要在同一时段再添加普通说明层、摄像头全屏或聚光。字幕、人声和既有背景音乐保留；需要留在代码视频上方的既有角标或品牌贴片应先置于顶层。
- 查看源帧时用 spokenText 对照当句，nearbySpeech 回查前后文。逐段对比生成结果返回的三张预览与该段原话，再用 `canvas_snapshot` 抽查起始、动作、结果及跨切点两侧，核对节拍、字幕和操作区。遮住标题再看画面能否解释原话，同时对比各段主体和动画。若只是换字或重用无关的矩形、三角形、图标，立即 `html_update(id, html)` 原位重做并复查，保留切点和已有音效。按成片时间说明每段实际演示的变化。
