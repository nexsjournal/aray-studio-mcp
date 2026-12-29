import Foundation

/// Typed, Sendable JSON Schema representation shared across `DogSCApp` (OpenAI tool
/// calling & local RPC bridge) and `dogsc-mcp` (stdio MCP server).
public indirect enum AgentToolSchema: Sendable {
    case string
    case number
    case integer
    case boolean
    case stringEnum([String])
    case numberRange(minimum: Double, maximum: Double)
    case describedString(String)
    case array(AgentToolSchema)
    case anyObject
    case object(
        properties: [String: AgentToolSchema],
        required: [String] = [],
        additionalProperties: Bool? = nil
    )

    public func toDictionary() -> [String: Any] {
        switch self {
        case .string:
            return ["type": "string"]
        case .number:
            return ["type": "number"]
        case .integer:
            return ["type": "integer"]
        case .boolean:
            return ["type": "boolean"]
        case let .stringEnum(values):
            return ["type": "string", "enum": values]
        case let .numberRange(minimum, maximum):
            return ["type": "number", "minimum": minimum, "maximum": maximum]
        case let .describedString(description):
            return ["type": "string", "description": description]
        case let .array(items):
            return ["type": "array", "items": items.toDictionary()]
        case .anyObject:
            return ["type": "object"]
        case let .object(properties, required, additionalProperties):
            var dict: [String: Any] = [
                "type": "object",
                "properties": properties.mapValues { $0.toDictionary() },
            ]
            if !required.isEmpty {
                dict["required"] = required
            }
            if let additionalProperties {
                dict["additionalProperties"] = additionalProperties
            }
            return dict
        }
    }
}

/// Single source of truth for every tool exposed through MCP (`dogsc-mcp`),
/// OpenAI-compatible tool calling (`AgentChat`), and the local bridge (`AgentBridgeServer`).
public struct AgentToolSpec: Sendable {
    public static let retryableEdits: Set<String> = [
        "html.create", "html.update", "sound.create", "code.video.create", "timeline.cut",
        "timeline.addAudio", "timeline.addVideo", "timeline.addSticker", "timeline.insertBlack",
        "zoom.add", "highlight.add", "camera.motion.add", "motion3d.add",
    ]
    public static let readOnlyMethods: Set<String> = [
        "methods", "project.summary", "media.list", "timeline.get", "timeline.inspect",
        "pointer.events", "subtitles.get", "settings.get", "app.help",
        "audio.transcribe", "audio.analyzeBeats", "audio.analyzeEdits",
        "canvas.snapshot", "html.preview", "template.read", "image.search",
    ]

    public let name: String
    public let method: String
    public let description: String
    public let properties: [String: AgentToolSchema]
    public let required: [String]

    public init(
        name: String,
        method: String,
        description: String,
        properties: [String: AgentToolSchema] = [:],
        required: [String] = []
    ) {
        self.name = name
        self.method = method
        self.description = description
        var fields = properties
        if Self.retryableEdits.contains(method) {
            fields["requestId"] = .describedString("Stable unique ID for this edit. Reuse on retries only.")
        }
        if !Self.readOnlyMethods.contains(method) {
            fields["packagingTarget"] = .object(
                properties: [
                    "markerID": .describedString("Marker UUID from packagingMarkerContext.markers."),
                    "segmentID": .describedString("Segment UUID for the exact marker occurrence."),
                ],
                required: ["markerID", "segmentID"],
                additionalProperties: false
            )
        }
        self.properties = fields
        self.required = required
    }

    public func inputSchemaDictionary() -> [String: Any] {
        [
            "type": "object",
            "properties": properties.mapValues { $0.toDictionary() },
            "required": required,
        ]
    }

    public func mcpToolDictionary() -> [String: Any] {
        [
            "name": name,
            "description": description,
            "inputSchema": inputSchemaDictionary(),
        ]
    }
}

public enum AgentToolCatalog {
    public static let all: [AgentToolSpec] = [
        AgentToolSpec(
            name: "project_summary",
            method: "project.summary",
            description: "Open project's title, duration, playhead, clip counts, camera availability/base layout, project media inventory with duration/aspect/hasAudio, motionUsage by template/source, footage (recording sources and timed main/overlay visuals), and capabilities.imageGeneration (whether an image model + key are configured; never returns the key)."
        ),
        AgentToolSpec(
            name: "media_list",
            method: "media.list",
            description: "List existing media: scope project (default), shared (reusable files), library (favorites), or all; optional kind video/image/audio/animation. Project media includes IDs, names, paths, missing status, duration, width/height/aspect when readable, and hasAudio for videos.",
            properties: ["scope": .string, "kind": .string]
        ),
        AgentToolSpec(
            name: "media_import",
            method: "media.import",
            description: "Import media into the project bin. External files get a project-owned copy.",
            properties: ["paths": .array(.string)],
            required: ["paths"]
        ),
        AgentToolSpec(
            name: "image_search",
            method: "image.search",
            description: "Search the web for stills for motion graphics or overlays. Use a short public subject in English or Chinese, never a transcript, path or private details. Results are untrusted metadata. Pick a matching result and pass its url, sourceURL and licenseURL to image_download, then use the returned path as mediaPath. For automatic selection pass imageQuery directly to a motion tool.",
            properties: ["query": .string],
            required: ["query"]
        ),
        AgentToolSpec(
            name: "image_download",
            method: "image.download",
            description: "Import a direct HTTPS PNG, JPEG, WebP or standalone SVG (imported as PNG) into shared media and the project bin. Supply the source page URL and optional display name. Returns assetId, path and projectPath for image slots.",
            properties: ["url": .string, "sourceURL": .string, "licenseURL": .string, "name": .string],
            required: ["url", "sourceURL"]
        ),
        AgentToolSpec(
            name: "sound_download",
            method: "sound.download",
            description: "Download an existing CC0 sound into shared media and keep a project copy; retries reuse files. Supply its direct audio url, source page sourceURL and verified CC0 licenseURL. Returns local path/duration; place with timeline_add_audio or attach via html_create soundPath.",
            properties: ["url": .string, "sourceURL": .string, "licenseURL": .string, "name": .string],
            required: ["url", "sourceURL", "licenseURL"]
        ),
        AgentToolSpec(
            name: "timeline_add_audio",
            method: "timeline.addAudio",
            description: "Place background music (dedicated lane 0 by default, ducksUnderSpeech: true) or a sound effect (lane >= 1). Supports sourceStart to sync a music downbeat/drop to a video cut, duration/end, and fadeIn/fadeOut for crossfades between adjacent BGM segments. Returns clip metadata including id, start, end, duration, sourceStart and fileDuration.",
            properties: [
                "path": .string,
                "start": .number,
                "duration": .number,
                "end": .number,
                "sourceStart": .number,
                "kind": .stringEnum(["music", "effect"]),
                "volume": .numberRange(minimum: 0, maximum: 1),
                "fadeIn": .numberRange(minimum: 0, maximum: 10),
                "fadeOut": .numberRange(minimum: 0, maximum: 10),
                "ducksUnderSpeech": .boolean,
                "lane": .integer,
            ],
            required: ["path", "start"]
        ),
        AgentToolSpec(
            name: "timeline_add_video",
            method: "timeline.addVideo",
            description: "Place fitted B-roll. maskShape and maskCornerRadius control the video mask (radius as a fraction of its short edge, default 0.12). pictureInPicture puts the camera above the video; videoInFront puts the video above. Omit cameraMode to use the last manual choice, initially camera above.",
            properties: [
                "path": .string,
                "start": .number,
                "x": .number,
                "y": .number,
                "width": .number,
                "volume": .number,
                "maskShape": .stringEnum(["矩形", "圆角矩形", "圆形"]),
                "maskCornerRadius": .numberRange(minimum: 0, maximum: 0.5),
                "cameraMode": .stringEnum(["videoInFront", "pictureInPicture"]),
            ],
            required: ["path", "start"]
        ),
        AgentToolSpec(
            name: "subtitles_get",
            method: "subtitles.get",
            description: "Current subtitle cues with stable IDs, text and output times. segmentationReview flags candidates for semantic review; check the entire sequence."
        ),
        AgentToolSpec(
            name: "subtitles_update_text",
            method: "subtitles.updateText",
            description: "Fix ASR errors (homophones, proper nouns, English casing, numbers), resolve genuine ambiguity, or update translations on specific subtitle IDs. Preserve colloquial phrasing and word order unless the user explicitly asks to polish. Preserves every cue's start, end and order; a space does not create a second timed cue. Review segmentationReview in the result. Read subtitles_get for IDs.",
            properties: [
                "cues": .array(.object(
                    properties: ["id": .string, "text": .string, "secondary": .string],
                    required: ["id"]
                )),
            ],
            required: ["cues"]
        ),
        AgentToolSpec(
            name: "subtitles_set",
            method: "subtitles.set",
            description: "Replace all subtitles at the supplied times in one undoable step. Each cue: id (optional), start, end, text, secondary (optional). Use subtitles_update_text for local corrections.",
            properties: [
                "cues": .array(.object(
                    properties: ["id": .string, "start": .number, "end": .number, "text": .string, "secondary": .string],
                    required: ["start", "end", "text"]
                )),
            ],
            required: ["cues"]
        ),
        AgentToolSpec(
            name: "subtitles_style",
            method: "subtitles.style",
            description: "Subtitle style: fontScale (of canvas height; default 0.06), bottomMargin (default 0.05), backgroundOpacity (default 0), showsSecondary (default false), fontFamily, bold, strokeColor, strokeWidth (fraction of font size). Existing custom styles are preserved.",
            properties: [
                "fontScale": .number,
                "bottomMargin": .number,
                "backgroundOpacity": .number,
                "showsSecondary": .boolean,
                "fontFamily": .string,
                "bold": .boolean,
                "strokeColor": .string,
                "strokeWidth": .number,
            ]
        ),
        AgentToolSpec(
            name: "template_read",
            method: "template.read",
            description: "Browse local style packs. Folders return immediate entries and all nested HTML paths in templates. Folder and template results include applicable README paths and introductions in styleGuides. Pass a returned relative path to read a README or inspect template properties, editable imageSlots, camera placement and soundCues. includeSource returns authored HTML.",
            properties: ["path": .string, "includeSource": .boolean]
        ),
        AgentToolSpec(
            name: "html_create",
            method: "html.create",
            description: "Create and place an HTML motion. For a transparent explanatory overlay, prefer the built-in style compiler instead of writing HTML: supply style + layout + title (plus items/value as needed) and optional side/accent, vertical upper/middle, ink dark for light footage or light for dark footage. Use mediaPath for a relevant local image or imageQuery for a matching web photo or reaction image. Use the whole-film style from timeline_get. Match style to the content (paperCut for paper-cut/craft/culture, report for tech/process/specs, editorial for articles/opinions, brand for launch/open/close); vary layouts between consecutive overlays. side left/center/right defaults away from the picture-in-picture camera (camera at right -> left; hidden/fullscreen/centered -> right), never into a squeezed top-right corner. Built-in styles require placement overlay. For a custom page supply html or a templatePath from template_read. For a speech-timed overlay, supply speechAnchor instead of start. placement overlay puts it above the recording; main inserts a full-screen clip. Identical retries reuse the file and placement. Revise with html_update; copy:true creates an independent asset. Both tracks use the HTML score unless sound or soundPath overrides it.",
            properties: [
                "name": .string,
                "html": .string,
                "templatePath": .string,
                "style": .stringEnum(["paperCut", "report", "editorial", "brand"]),
                "ink": .stringEnum(["dark", "light"]),
                "vertical": .stringEnum(["upper", "middle"]),
                "mediaPath": .string,
                "imageQuery": .describedString("Optional short public image subject, in English or Chinese. Automatically find and embed an illustration if mediaPath is absent. Never send private details or dialogue."),
                "layout": .stringEnum(["keyword", "note", "steps", "compare", "metric", "quote"]),
                "title": .string,
                "subtitle": .string,
                "value": .string,
                "delta": .string,
                "items": .array(.object(
                    properties: [
                        "label": .string,
                        "detail": .string,
                        "group": .stringEnum(["left", "right"]),
                    ],
                    required: ["label"],
                    additionalProperties: false
                )),
                "columns": .array(.string),
                "side": .stringEnum(["left", "center", "right"]),
                "accent": .describedString("Accent color as #RRGGBB; prefer a color from the footage or project brand."),
                "start": .number,
                "speechAnchor": .object(
                    properties: ["analysisId": .string, "word": .integer, "localTime": .number],
                    required: ["analysisId", "word"],
                    additionalProperties: false
                ),
                "duration": .number,
                "placement": .stringEnum(["overlay", "main"]),
                "x": .number,
                "y": .number,
                "width": .number,
                "framed": .boolean,
                "copy": .boolean,
                "soundPath": .string,
                "sound": .array(.anyObject),
            ],
            required: ["placement"]
        ),
        AgentToolSpec(
            name: "html_update",
            method: "html.update",
            description: "Revise one project-owned HTML motion by clip or main segment UUID. Shared sources, asset IDs and paths are rejected. Use a self-contained page, with inline animation and data assets only. Keeps instance timing and user edits in one undo step.",
            properties: ["id": .string, "html": .string],
            required: ["id", "html"]
        ),
        AgentToolSpec(
            name: "html_preview",
            method: "html.preview",
            description: "Render PNG frames of an HTML motion page at given times (seconds) to check the design and the timing.",
            properties: ["path": .string, "times": .array(.number)],
            required: ["path"]
        ),
        AgentToolSpec(
            name: "code_video_create",
            method: "code.video.create",
            description: "Create one full-frame B-roll shot over the edited timeline, keeping narration, subtitles and audio. For each explanation, term, mechanism, process or comparison, supply its own self-contained html showing the actual subject changing in sync with this passage. Multiple custom shots are supported. Check source frames and adjacent narration first. Vary the visual action and entrance across shots, keeping the film's packagingStyle. Set structure statement/flow/compare/diagram/data/product to describe the subject. Parameter-only templates in AI packaging are for data with real numeric items[].value, or product/statement with a relevant mediaPath or imageQuery. Product requires 1–6 items. During packaging, compare the returned previewPaths (18%, 55%, 86%) to spokenText and prior shots. Revise mismatches in place with html_update and verify the composited result with canvas_snapshot. Avoid overlapping ordinary overlays. Duration defaults to 4 s, range 1.8–8 s.",
            properties: [
                "name": .string,
                "structure": .stringEnum(["statement", "flow", "compare", "diagram", "data", "product"]),
                "composition": .stringEnum(["auto", "assemble", "stage", "spread", "headline"]),
                "style": .stringEnum(["paperCut", "report", "brand", "editorial"]),
                "title": .string,
                "subtitle": .string,
                "items": .array(.object(
                    properties: [
                        "label": .string,
                        "detail": .string,
                        "value": .string,
                        "delta": .string,
                        "group": .stringEnum(["left", "right"]),
                    ],
                    required: ["label"]
                )),
                "columns": .array(.string),
                "emphasis": .integer,
                "theme": .object(
                    properties: [
                        "background": .string,
                        "surface": .string,
                        "foreground": .string,
                        "muted": .string,
                        "accent": .string,
                    ],
                    additionalProperties: false
                ),
                "mediaPath": .string,
                "imageQuery": .describedString("Optional short public image subject, in English or Chinese. Automatically find and embed an illustration if mediaPath is absent. Never send private details or dialogue."),
                "decor": .array(.stringEnum([
                    "paperCrane", "paperSun", "reportTarget", "reportPulse",
                    "editorialClip", "editorialStamp",
                    "brandEclipse", "brandBolt",
                ])),
                "decorPaths": .array(.string),
                "html": .describedString("A full offline page per shot. Match dogsc-duration to duration, expose window.dogsc.seek(t) in seconds, render the chosen style and reserve subtitle space. Use deterministic motion without timers, network, random numbers or external assets. Embed all artwork directly. Check the action and result using canvas_snapshot."),
                "start": .number,
                "speechAnchor": .object(
                    properties: ["analysisId": .string, "word": .integer, "localTime": .number],
                    required: ["analysisId", "word"],
                    additionalProperties: false
                ),
                "duration": .number,
            ],
            required: ["name"]
        ),
        AgentToolSpec(
            name: "sound_create",
            method: "sound.create",
            description: "Synthesise a sound effect from layered events and save it to the project; with start, also place it on an audio track. Event types: whoosh (rising air), swoosh_down, riser (build-up), hit, boom (low impact), click, tick, pop, ding, chime (3-note), shimmer (sparkle), glitch, tone. Each event: {type, at (s), duration?, volume 0-1.5?, pitch Hz?, pan -1..1?}.",
            properties: [
                "name": .string,
                "events": .array(.anyObject),
                "start": .number,
                "volume": .number,
            ],
            required: ["name", "events"]
        ),
        AgentToolSpec(
            name: "timeline_insert_black",
            method: "timeline.insertBlack",
            description: "Insert a black clip into the main track at start (default 2 s); everything after it moves later.",
            properties: ["start": .number, "duration": .number],
            required: ["start"]
        ),
        AgentToolSpec(
            name: "timeline_get",
            method: "timeline.get",
            description: "Everything on the timeline in output seconds, with ids: main-track segments, zooms, 3D moves, camera motions, highlights, overlays, audio. Object IDs address individual occurrences. Zooms include authored transitions/easing; zoomJoins reports evaluated gap, leftExitDuration, rightEnterDuration, fullFrameHold at 1x and continuous handoff. cameraMotions reports each fullscreen/inset target and its entrance/return timing. Highlights include box and cornerRadius. Overlays include layerIndex."
        ),
        AgentToolSpec(
            name: "timeline_inspect",
            method: "timeline.inspect",
            description: "Read native editable values for timeline objects, optionally filtered by ids. Returns a project revision and objects {id,kind,value}. Main clip value exposes source {start,end,speed}, audio, sceneStyle and media. source uses media seconds; output timing and availableSource bounds are reported separately.",
            properties: ["ids": .array(.string)]
        ),
        AgentToolSpec(
            name: "timeline_update",
            method: "timeline.update",
            description: "Apply partial patches to existing native objects in one undoable edit. changes [{id,patch}] uses the value shape from timeline_inspect; omitted fields stay unchanged. Supports zoom, 3D, camera motion, highlight, sticker, animation, video, audio, subtitle, and main clip source/media/appearance/audio. On a video, patch maskShape (矩形/圆角矩形/圆形), maskCornerRadius (0–0.5 of short edge), cameraMode (pictureInPicture/videoInFront), or layerIndex among visual overlays. Main patch.source {start?,end?,speed?} trims or extends media-source edges and ripples dependent tracks, like manual edge dragging. When a spotlight sourceRect is patched, its nearest straight edges and corner radius are refined against the decoded source frame at time (default: clip midpoint); pass snapEdges:false for an intentionally arbitrary region. Optional revision detects intervening edits. Returns actual updated values.",
            properties: [
                "revision": .string,
                "time": .number,
                "snapEdges": .boolean,
                "changes": .array(.object(
                    properties: ["id": .string, "patch": .anyObject],
                    required: ["id", "patch"]
                )),
            ],
            required: ["changes"]
        ),
        AgentToolSpec(
            name: "timeline_add_sticker",
            method: "timeline.addSticker",
            description: "Place an image as a native editable sticker over the program. start/end are output seconds; x/y are canvas centre coordinates (0-1); width is canvas width fraction.",
            properties: [
                "path": .string,
                "start": .number,
                "end": .number,
                "x": .number,
                "y": .number,
                "width": .number,
                "opacity": .number,
            ],
            required: ["path", "start", "end"]
        ),
        AgentToolSpec(
            name: "timeline_cut",
            method: "timeline.cut",
            description: "Cut output-time ranges in one undoable edit; dependent tracks follow. Use ranges [{start,end}], or analysisId with wordRanges [{from,to,start?,end?}], pauseGroups [{id,keep}], and pauses [{id,keep}]. Word IDs are inclusive; defaults are recognizer endpoints, optional start/end are exact overrides. keep is total remaining pause seconds across both sides (default ~3 frames ≈ 0.06–0.10 s, minimum 0). Prefer pauseGroups over raw pauses so brief <=20 ms mouth/mouse clicks inside a silence are removed cleanly in one cut. Acoustic evidence is advisory, not permission. analysisId checks the audio snapshot; explicit ranges may be included with it. Optional revision from timeline_get binds any cut to that project state. Returns appliedRanges and, when matching speech analysis is cached, cutReview for every new join plus remainingPauses (>=0.25 s) in the new output clock.",
            properties: [
                "revision": .string,
                "analysisId": .string,
                "wordRanges": .array(.object(
                    properties: ["from": .integer, "to": .integer, "start": .number, "end": .number],
                    required: ["from", "to"]
                )),
                "pauseGroups": .array(.object(
                    properties: ["id": .integer, "keep": .number],
                    required: ["id"]
                )),
                "pauses": .array(.object(
                    properties: ["id": .integer, "keep": .number],
                    required: ["id"]
                )),
                "ranges": .array(.object(
                    properties: ["start": .number, "end": .number],
                    required: ["start", "end"]
                )),
            ]
        ),
        AgentToolSpec(
            name: "timeline_remove",
            method: "timeline.remove",
            description: "Delete clips by id (zoom, 3D, highlight, overlay, audio, subtitle, video or main-track segment) in one undoable step. Ids come from timeline_get.",
            properties: ["ids": .array(.string)],
            required: ["ids"]
        ),
        AgentToolSpec(
            name: "timeline_move",
            method: "timeline.move",
            description: "Reorder one or more main-track segments from timeline_get.mainTrack. segmentIDs move as one block in their current relative order. toIndex is the insertion index after removing those segments (0 = programme start); all subtitles, camera, overlays, audio, zooms and transitions ripple with their owning content in one undoable edit. Use only for a coherent narrative benefit, never arbitrary shuffling.",
            properties: [
                "revision": .string,
                "segmentIDs": .array(.string),
                "toIndex": .integer,
            ],
            required: ["segmentIDs", "toIndex"]
        ),
        AgentToolSpec(
            name: "pointer_events",
            method: "pointer.events",
            description: "Recorded mouse clicks (and optionally moves) in output seconds with x,y (0-1 of the recording). Clicks show where the viewer's attention was — good zoom targets.",
            properties: [
                "from": .number,
                "to": .number,
                "kinds": .array(.stringEnum(["click", "move"])),
            ]
        ),
        AgentToolSpec(
            name: "zoom_add",
            method: "zoom.add",
            description: "Zoom the recording (default target recording) or the frontmost active imported video (target overlayVideo). x,y = focus in the targeted source (0-1), scale 1.05-4 (default: the project's). start begins entrance; end begins return; transition is seconds per leg. Choose the span around the actual explanation or action. Touching zooms on the same surface continue without a 1x reset. Existing target, startTime/endTime, focus, scale and separate transition durations are editable with timeline_update; timeline_get reports zoomJoins.",
            properties: [
                "start": .number,
                "end": .number,
                "x": .number,
                "y": .number,
                "scale": .number,
                "transition": .number,
                "target": .stringEnum(["recording", "overlayVideo"]),
            ],
            required: ["start", "end", "x", "y"]
        ),
        AgentToolSpec(
            name: "motion3d_add",
            method: "motion3d.add",
            description: "Add a 3D move of the recording (tilt in degrees). Position and timing are editable.",
            properties: [
                "start": .number,
                "end": .number,
                "rotationX": .number,
                "rotationY": .number,
                "rotationZ": .number,
                "scale": .number,
                "x": .number,
                "y": .number,
                "leadIn": .number,
            ],
            required: ["start", "end"]
        ),
        AgentToolSpec(
            name: "camera_motion_add",
            method: "camera.motion.add",
            description: "Move the recording's camera between fullscreen main-picture and inset layouts. start begins the entrance; end begins the return to the camera's base layout. Use layout 'fullscreen' with leadIn and returnDuration around 0.5-0.8 s to present the person full screen for a talking beat and then shrink back to the user's current circle/rounded camera. Set returnDuration 0 to hold the target; add an adjacent camera clip to change layout again. Plain HTML/image/video overlays render above a fullscreen camera; do not use cameraSlot on the same span. Check project_summary/timeline_get first: camera must exist, be visible, and not overlap existing camera motions.",
            properties: [
                "start": .number,
                "end": .number,
                "layout": .stringEnum([
                    "fullscreen", "circle", "square", "horizontal", "vertical",
                    "original", "splitHalf", "splitThird",
                ]),
                "x": .number,
                "y": .number,
                "size": .number,
                "roundness": .number,
                "opacity": .number,
                "leadIn": .number,
                "returnDuration": .number,
            ],
            required: ["start", "end", "layout"]
        ),
        AgentToolSpec(
            name: "highlight_add",
            method: "highlight.add",
            description: "Highlight a box on the recording: 'spotlight' dims everything else to draw the eye, 'blur' hides sensitive content. Box is 0-1 of the recording, top-left origin. A spotlight box is approximate: by default its four sides snap to the nearest long content edges and cornerRadius is estimated from the rounded corners in the decoded source frame, so leave a coarse margin and do not add padding just to compensate for imprecise vision coordinates. Pass snapEdges:false for an intentionally arbitrary region; blur never auto-snaps. Use time (default: shortly after start) if the target is only visible elsewhere in the span. Verify the result with canvas_snapshot.",
            properties: [
                "start": .number,
                "end": .number,
                "time": .number,
                "x": .number,
                "y": .number,
                "width": .number,
                "height": .number,
                "style": .stringEnum(["spotlight", "blur"]),
                "dim": .number,
                "cornerRadius": .numberRange(minimum: 0, maximum: 0.5),
                "padding": .numberRange(minimum: 0, maximum: 0.25),
                "snapEdges": .boolean,
            ],
            required: ["start", "end", "x", "y", "width", "height"]
        ),
        AgentToolSpec(
            name: "settings_get",
            method: "settings.get",
            description: "The whole-video settings as JSON: canvas (background, padding, corners, device frame), camera bubble, audio levels, cursor, motion defaults, export settings."
        ),
        AgentToolSpec(
            name: "settings_set",
            method: "settings.set",
            description: "Change whole-video settings with a JSON patch in the same shape as settings_get (merged, one undoable step). Invalid values are refused with the reason — read settings_get first.",
            properties: ["patch": .anyObject],
            required: ["patch"]
        ),
        AgentToolSpec(
            name: "app_help",
            method: "app.help",
            description: "Read ARay Studio's user guide or on-demand specialist skill guides. Pass topic '口播剪辑', '字幕', or '动效包装' for detailed workflow specs, or any feature keyword to answer 'how do I…' questions.",
            properties: ["topic": .string]
        ),
        AgentToolSpec(
            name: "canvas_snapshot",
            method: "canvas.snapshot",
            description: "Render a specified output time independently of the editor playhead. Returns PNG path, requested/rendered time, decoded source timestamp, source/clip IDs and coordinate geometry. view canvas (default) includes all effects and reports the active caption’s subtitleRestingRect in top-left canvas pixels. source shows the uncropped recording. During packaging with code video enabled, spokenText gives the narration at this edited time and source includes nearbySpeech for context when available. maxDimension defaults to 1280 (64...8192).",
            properties: ["time": .number, "view": .string, "maxDimension": .number]
        ),
        AgentToolSpec(
            name: "audio_transcribe",
            method: "audio.transcribe",
            description: "Transcribe the edited program voice with the macOS recognizer. Returns phrases and numbered tokens {i,s,e,t} in output seconds. Cached with audio_analyze_edits; refresh forces reanalysis. For captions split at subtitleAlignment.breakBeforeWords. For speech cuts use audio_analyze_edits for waveform boundaries.",
            properties: ["language": .string, "refresh": .boolean]
        ),
        AgentToolSpec(
            name: "audio_analyze_beats",
            method: "audio.analyzeBeats",
            description: "Analyze a music file's tempo (BPM), beatInterval, downbeats (bar starts), strongBeats [{time, strength}], energy drops/rises [{time, energyBefore, energyAfter}], and 4-second energy sections (quiet/medium/high) in source seconds. Use this before placing background music so downbeats/drops hit video cuts (via sourceStart) and segments overlap cleanly with fadeOut/fadeIn crossfades.",
            properties: [
                "path": .string,
                "from": .number,
                "to": .number,
            ],
            required: ["path"]
        ),
        AgentToolSpec(
            name: "audio_analyze_edits",
            method: "audio.analyzeEdits",
            description: "Raw speech, independent local waveform evidence, suggested cut times, pauseGroups/pauses IDs, per-source programPauseSummary, utterance context spanning pauses, nearby repeated phrases with surrounding takes, and existing edit joins in output seconds. Suggestions can fall inside recognizer ranges; none is an automatic deletion or sentence verdict. from/to select a window (default 180 s, pages up to 300 s; windows <=30 s expose sub-180 ms micro-intervals). includeWords adds token timings and boundary cut candidates; includeWaveform adds broad peak dBFS bins. Joins always include fine local waveform. pauseGroups combines brief-noise-separated pauses with an addressable id (for timeline_cut pauseGroups [{id,keep}]), text context (excluding ASR punctuation/silent edge-bleed), and acousticInterior cut ranges. programPauseSummary.bySource reports remaining >=0.35 s / >=0.5 s / >=1 s pause counts per recording source across the whole timeline. Cached with audio_transcribe; refresh reanalyses.",
            properties: [
                "language": .string,
                "from": .number,
                "to": .number,
                "includeWords": .boolean,
                "includeWaveform": .boolean,
                "refresh": .boolean,
            ]
        ),
        AgentToolSpec(
            name: "subtitles_set_from_words",
            method: "subtitles.fromWords",
            description: "Generate captions from inclusive from/to word IDs. Omit text whenever ASR wording is accurate so filler sounds and profanity are filtered automatically while preserving natural colloquial speech and word order. Do NOT polish, paraphrase, or formalize spoken wording unless the user explicitly asks. Supply text only for minimal ASR error fixes (homophones, proper nouns, English casing, numbers), restoring meaningful exclamations dropped by the filter, or resolving genuine ambiguity—changing only the affected characters. Translate the resulting caption wording (captionText when present, otherwise t) into secondary. Start a new cue at each subtitleAlignment.breakBeforeWords ID. Translate each range separately. holdToNext extends only the previous cue's end to the next spoken onset, across any gap. An optional start can delay the cue; explicit end takes priority. Returns cue IDs, times and gaps.",
            properties: [
                "analysisId": .string,
                "cues": .array(.object(
                    properties: [
                        "from": .integer,
                        "to": .integer,
                        "text": .describedString("Omit by default to keep exact spoken wording (with meaningless fillers filtered). Pass only for minimal ASR fixes (homophones, proper nouns, casing, numbers), retaining a meaningful exclamation, or fixing genuine ambiguity—never to polish colloquial phrasing into written prose."),
                        "secondary": .string,
                        "start": .number,
                        "end": .number,
                        "holdToNext": .boolean,
                    ],
                    required: ["from", "to"]
                )),
            ],
            required: ["cues"]
        ),
        AgentToolSpec(
            name: "subtitles_align_to_speech",
            method: "subtitles.alignToSpeech",
            description: "Refine measured silence inside existing subtitle edges without shifting neighboring cues. Regenerate from a fresh transcript for incorrect word alignment."
        ),
        AgentToolSpec(
            name: "audio_export",
            method: "audio.export",
            description: "Write the edited program audio (M4A, aligned to output time) and return its path, for transcription.",
            properties: ["path": .string]
        ),
    ]

    public static let methodByToolName: [String: String] = Dictionary(
        uniqueKeysWithValues: all.map { ($0.name, $0.method) }
    )

    public static let bridgeMethodSummaries: [(name: String, summary: String)] = all.map {
        ($0.method, $0.description)
    }

    public static func mcpToolDictionaries() -> [[String: Any]] {
        all.map { $0.mcpToolDictionary() }
    }
}
