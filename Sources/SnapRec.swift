import Cocoa
import Carbon
import ScreenCaptureKit
import CoreMedia
import AVFoundation
import ImageIO
import UniformTypeIdentifiers

// MARK: - Simple File Logger

func logMsg(_ msg: String) {
    let line = "[\(ISO8601DateFormatter().string(from: Date()))] \(msg)\n"
    let logURL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/SnapRec.log")
    if let data = line.data(using: .utf8) {
        if FileManager.default.fileExists(atPath: logURL.path),
           let handle = try? FileHandle(forWritingTo: logURL) {
            handle.seekToEndOfFile()
            handle.write(data)
            try? handle.close()
        } else {
            try? data.write(to: logURL)
        }
    }
}

// MARK: - Global Hotkey Manager (Carbon RegisterEventHotKey - no Accessibility permission needed)

enum HotkeyPreset: String, CaseIterable {
    case cmdShift6 = "cmd_shift_6"
    case ctrlShift4 = "ctrl_shift_4"
    case optShift4 = "opt_shift_4"
    case cmdShift3 = "cmd_shift_3"

    var label: String {
        switch self {
        case .cmdShift6:  return "⌘⇧6 (Command + Shift + 6)"
        case .ctrlShift4: return "⌃⇧4 (Control + Shift + 4)"
        case .optShift4:  return "⌥⇧4 (Option + Shift + 4)"
        case .cmdShift3:  return "⌘⇧3 (Command + Shift + 3)"
        }
    }

    var shortLabel: String {
        switch self {
        case .cmdShift6:  return "⌘⇧6"
        case .ctrlShift4: return "⌃⇧4"
        case .optShift4:  return "⌥⇧4"
        case .cmdShift3:  return "⌘⇧3"
        }
    }

    var keyCode: UInt32 {
        switch self {
        case .cmdShift6: return UInt32(kVK_ANSI_6)
        case .ctrlShift4, .optShift4: return UInt32(kVK_ANSI_4)
        case .cmdShift3: return UInt32(kVK_ANSI_3)
        }
    }

    var modifiers: UInt32 {
        switch self {
        case .cmdShift6, .cmdShift3: return UInt32(cmdKey | shiftKey)
        case .ctrlShift4: return UInt32(controlKey | shiftKey)
        case .optShift4:  return UInt32(optionKey | shiftKey)
        }
    }
}

final class HotkeyManager {
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    private let onTrigger: () -> Void

    init(onTrigger: @escaping () -> Void) {
        self.onTrigger = onTrigger
        installHandler()
    }

    deinit {
        unregister()
        if let handler = eventHandler {
            RemoveEventHandler(handler)
        }
    }

    private func installHandler() {
        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(
            GetApplicationEventTarget(),
            { (_, _, userData) -> OSStatus in
                guard let userData = userData else { return noErr }
                let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
                DispatchQueue.main.async {
                    manager.onTrigger()
                }
                return noErr
            },
            1,
            &eventSpec,
            selfPtr,
            &eventHandler
        )
    }

    func register(preset: HotkeyPreset) {
        unregister()
        let hotKeyID = EventHotKeyID(signature: OSType(0x53524543), id: 1) // 'SREC'
        let status = RegisterEventHotKey(
            preset.keyCode,
            preset.modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        logMsg("Registered hotkey \(preset.shortLabel) status=\(status)")
    }

    func unregister() {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
    }
}

// MARK: - Selection Overlay (100% transparent, no screen greying out)

final class SelectionOverlayView: NSView {
    weak var selector: RegionSelector?
    var selectionRect: NSRect = .zero {
        didSet { needsDisplay = true }
    }
    var currentMousePoint: NSPoint = .zero {
        didSet { needsDisplay = true }
    }
    var isDragging = false

    override var acceptsFirstResponder: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
    }

    override func mouseDown(with event: NSEvent) {
        selector?.handleMouseDown()
    }

    override func mouseDragged(with event: NSEvent) {
        selector?.handleMouseDragged()
    }

    override func mouseUp(with event: NSEvent) {
        selector?.handleMouseUp()
    }

    override func rightMouseDown(with event: NSEvent) {
        selector?.cancelSelection()
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Escape
            selector?.cancelSelection()
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        // Keep the background 100% transparent — never grey out the screen!
        NSColor.clear.setFill()
        bounds.fill()

        guard isDragging, selectionRect.width > 1, selectionRect.height > 1 else {
            return
        }

        // Subtle Cmd+Shift+4 style translucent fill inside the dragged box
        NSColor.white.withAlphaComponent(0.08).setFill()
        selectionRect.fill()

        // Crisp white + dark border
        let outerPath = NSBezierPath(rect: selectionRect)
        outerPath.lineWidth = 1.5
        NSColor.white.withAlphaComponent(0.95).setStroke()
        outerPath.stroke()

        let innerPath = NSBezierPath(rect: selectionRect.insetBy(dx: 1, dy: 1))
        innerPath.lineWidth = 1.0
        NSColor.black.withAlphaComponent(0.45).setStroke()
        innerPath.stroke()

        // Dimension badge (W × H)
        let w = Int(round(selectionRect.width))
        let h = Int(round(selectionRect.height))
        let text = "\(w) × \(h)"
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium),
            .foregroundColor: NSColor.white
        ]
        let textSize = (text as NSString).size(withAttributes: attrs)
        let paddingH: CGFloat = 7
        let paddingV: CGFloat = 3
        let badgeSize = NSSize(width: textSize.width + paddingH * 2, height: textSize.height + paddingV * 2)

        var badgeOrigin = NSPoint(
            x: currentMousePoint.x + 14,
            y: currentMousePoint.y - badgeSize.height - 14
        )
        if badgeOrigin.x + badgeSize.width > bounds.maxX - 8 {
            badgeOrigin.x = currentMousePoint.x - badgeSize.width - 14
        }
        if badgeOrigin.y < bounds.minY + 8 {
            badgeOrigin.y = currentMousePoint.y + 14
        }

        let badgeRect = NSRect(origin: badgeOrigin, size: badgeSize)
        let badgePath = NSBezierPath(roundedRect: badgeRect, xRadius: 5, yRadius: 5)
        NSColor.black.withAlphaComponent(0.75).setFill()
        badgePath.fill()

        (text as NSString).draw(
            at: NSPoint(x: badgeRect.origin.x + paddingH, y: badgeRect.origin.y + paddingV),
            withAttributes: attrs
        )
    }
}

final class SelectionOverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class RegionSelector {
    private var windows: [SelectionOverlayWindow] = []
    private var views: [SelectionOverlayView] = []
    private var startPointGlobal: NSPoint = .zero
    private var keyMonitor: Any?
    private var completion: ((NSRect?) -> Void)?

    func beginSelection(completion: @escaping (NSRect?) -> Void) {
        cancelCleanup()
        self.completion = completion

        let mouseLoc = NSEvent.mouseLocation
        var keyWindow: SelectionOverlayWindow?

        for screen in NSScreen.screens {
            let win = SelectionOverlayWindow(
                contentRect: screen.frame,
                styleMask: .borderless,
                backing: .buffered,
                defer: false
            )
            win.isReleasedWhenClosed = false
            win.level = .screenSaver
            win.backgroundColor = .clear
            win.isOpaque = false
            win.hasShadow = false
            win.ignoresMouseEvents = false
            win.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

            let view = SelectionOverlayView(frame: NSRect(origin: .zero, size: screen.frame.size))
            view.selector = self
            win.contentView = view
            win.invalidateCursorRects(for: view)

            if screen.frame.contains(mouseLoc) {
                keyWindow = win
            }
            win.orderFrontRegardless()

            windows.append(win)
            views.append(view)
        }

        NSApp.activate()
        if let kw = keyWindow ?? windows.first {
            kw.makeKeyAndOrderFront(nil)
            if let v = kw.contentView {
                kw.makeFirstResponder(v)
            }
        }
        NSCursor.crosshair.set()

        // Global Escape key monitor as fallback if focus is elsewhere
        keyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 {
                DispatchQueue.main.async {
                    self?.cancelSelection()
                }
            }
        }
    }

    func handleMouseDown() {
        let globalPoint = NSEvent.mouseLocation
        startPointGlobal = globalPoint
        updateViews(withGlobalPoint: globalPoint, isDragging: true)
    }

    func handleMouseDragged() {
        let globalPoint = NSEvent.mouseLocation
        updateViews(withGlobalPoint: globalPoint, isDragging: true)
    }

    func handleMouseUp() {
        let globalPoint = NSEvent.mouseLocation
        let rect = normalizedRect(from: startPointGlobal, to: globalPoint)
        if rect.width >= 10 && rect.height >= 10 {
            finish(with: rect)
        } else {
            finish(with: nil)
        }
    }

    func cancelSelection() {
        finish(with: nil)
    }

    private func updateViews(withGlobalPoint point: NSPoint, isDragging: Bool) {
        let rect = normalizedRect(from: startPointGlobal, to: point)

        for (win, view) in zip(windows, views) {
            let localOrigin = NSPoint(
                x: rect.origin.x - win.frame.origin.x,
                y: rect.origin.y - win.frame.origin.y
            )
            let localMouse = NSPoint(
                x: point.x - win.frame.origin.x,
                y: point.y - win.frame.origin.y
            )
            view.isDragging = isDragging
            view.currentMousePoint = localMouse
            view.selectionRect = NSRect(origin: localOrigin, size: rect.size)
        }
    }

    private func normalizedRect(from p1: NSPoint, to p2: NSPoint) -> NSRect {
        NSRect(
            x: min(p1.x, p2.x),
            y: min(p1.y, p2.y),
            width: abs(p2.x - p1.x),
            height: abs(p2.y - p1.y)
        )
    }

    private func finish(with rect: NSRect?) {
        let cb = completion
        completion = nil
        cancelCleanup()
        cb?(rect)
    }

    private func cancelCleanup() {
        if let k = keyMonitor {
            NSEvent.removeMonitor(k)
            keyMonitor = nil
        }
        NSCursor.arrow.set()
        for win in windows {
            win.orderOut(nil)
        }
        windows.removeAll()
        views.removeAll()
    }
}

enum RecordingFormat: String, CaseIterable {
    case mp4 = "mp4"
    case mov = "mov"
    case gif = "gif"

    var label: String {
        switch self {
        case .mp4: return "MP4 (.mp4)"
        case .mov: return "MOV (.mov)"
        case .gif: return "GIF (.gif)"
        }
    }

    var shortLabel: String {
        rawValue.uppercased()
    }

    var ext: String {
        rawValue
    }
}

func convertVideoToGIF(videoURL: URL, gifURL: URL) async throws {
    let asset = AVURLAsset(url: videoURL)
    let duration = try await asset.load(.duration)
    let durationSeconds = max(0.1, CMTimeGetSeconds(duration))

    let fps = 15.0
    let frameCount = max(1, min(900, Int(round(durationSeconds * fps))))
    let delay = durationSeconds / Double(frameCount)

    let generator = AVAssetImageGenerator(asset: asset)
    generator.maximumSize = CGSize(width: 1280, height: 1280)
    generator.requestedTimeToleranceBefore = .zero
    generator.requestedTimeToleranceAfter = .zero
    generator.appliesPreferredTrackTransform = true

    try? FileManager.default.removeItem(at: gifURL)
    guard let dest = CGImageDestinationCreateWithURL(
        gifURL as CFURL,
        UTType.gif.identifier as CFString,
        frameCount,
        nil
    ) else {
        throw NSError(domain: "SnapRec", code: 10, userInfo: [NSLocalizedDescriptionKey: "Failed to create GIF file."])
    }

    let fileProps: [CFString: Any] = [
        kCGImagePropertyGIFDictionary: [
            kCGImagePropertyGIFLoopCount: 0
        ]
    ]
    CGImageDestinationSetProperties(dest, fileProps as CFDictionary)

    let frameProps: [CFString: Any] = [
        kCGImagePropertyGIFDictionary: [
            kCGImagePropertyGIFUnclampedDelayTime: delay,
            kCGImagePropertyGIFDelayTime: delay
        ]
    ]

    for i in 0..<frameCount {
        let time = CMTime(seconds: Double(i) * delay, preferredTimescale: 600)
        let (cgImage, _) = try await generator.image(at: time)
        CGImageDestinationAddImage(dest, cgImage, frameProps as CFDictionary)
    }

    if !CGImageDestinationFinalize(dest) {
        throw NSError(domain: "SnapRec", code: 11, userInfo: [NSLocalizedDescriptionKey: "Failed to finalize GIF output."])
    }
}

// MARK: - ScreenCaptureKit Region Recorder

final class RegionRecorder: NSObject, SCRecordingOutputDelegate, SCStreamDelegate {
    private var stream: SCStream?
    private var recordingOutput: SCRecordingOutput?
    private var outputURL: URL?
    private var onFinished: ((Result<URL, Error>) -> Void)?
    private var didFinish = false

    var isRecording: Bool { stream != nil }

    func start(
        appKitRect: NSRect,
        includeMic: Bool,
        outputURL: URL,
        fileType: AVFileType,
        onStarted: @escaping (Error?) -> Void,
        onFinished: @escaping (Result<URL, Error>) -> Void
    ) {
        guard let targetScreen = NSScreen.screens.max(by: {
            let a = $0.frame.intersection(appKitRect)
            let b = $1.frame.intersection(appKitRect)
            return (a.width * a.height) < (b.width * b.height)
        }) else {
            onStarted(NSError(domain: "SnapRec", code: 1, userInfo: [NSLocalizedDescriptionKey: "No matching display found."]))
            return
        }

        let clamped = appKitRect.intersection(targetScreen.frame)
        guard clamped.width >= 10, clamped.height >= 10 else {
            onStarted(NSError(domain: "SnapRec", code: 2, userInfo: [NSLocalizedDescriptionKey: "Selection too small."]))
            return
        }

        let displayID = (targetScreen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? CGMainDisplayID()
        let scale = targetScreen.backingScaleFactor

        // Display-local top-left coordinates for SCStreamConfiguration.sourceRect
        let localX = floor(clamped.origin.x - targetScreen.frame.origin.x)
        let localY = floor(targetScreen.frame.maxY - clamped.maxY)
        let localW = floor(clamped.width)
        let localH = floor(clamped.height)

        let pixelW = max(2, Int(round(localW * scale)) & ~1)
        let pixelH = max(2, Int(round(localH * scale)) & ~1)

        self.outputURL = outputURL
        self.onFinished = onFinished
        self.didFinish = false

        logMsg("Starting capture displayID=\(displayID) sourceRect=(\(localX),\(localY),\(localW),\(localH)) pixels=\(pixelW)x\(pixelH) out=\(outputURL.path)")

        Task {
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
                guard let scDisplay = content.displays.first(where: { $0.displayID == displayID }) ?? content.displays.first else {
                    throw NSError(domain: "SnapRec", code: 3, userInfo: [NSLocalizedDescriptionKey: "Display unavailable for capture."])
                }

                let filter = SCContentFilter(display: scDisplay, excludingWindows: [])
                let config = SCStreamConfiguration()
                config.sourceRect = CGRect(x: localX, y: localY, width: localW, height: localH)
                config.width = pixelW
                config.height = pixelH
                config.minimumFrameInterval = CMTime(value: 1, timescale: 60)
                config.showsCursor = true
                config.captureMicrophone = includeMic

                let recConfig = SCRecordingOutputConfiguration()
                recConfig.outputURL = outputURL
                recConfig.outputFileType = fileType

                let newStream = SCStream(filter: filter, configuration: config, delegate: self)
                let recOutput = SCRecordingOutput(configuration: recConfig, delegate: self)
                try newStream.addRecordingOutput(recOutput)
                try await newStream.startCapture()

                await MainActor.run {
                    self.stream = newStream
                    self.recordingOutput = recOutput
                    logMsg("Capture started")
                    onStarted(nil)
                }
            } catch {
                logMsg("Capture start failed: \(error)")
                await MainActor.run {
                    self.stream = nil
                    self.recordingOutput = nil
                    self.onFinished = nil
                    onStarted(error)
                }
            }
        }
    }

    func stop() {
        guard let activeStream = stream else { return }
        logMsg("Stopping capture")
        Task {
            try? await activeStream.stopCapture()
        }
    }

    private func completeOnce(with result: Result<URL, Error>) {
        DispatchQueue.main.async {
            guard !self.didFinish else { return }
            self.didFinish = true
            let cb = self.onFinished
            self.stream = nil
            self.recordingOutput = nil
            self.onFinished = nil
            cb?(result)
        }
    }

    func recordingOutputDidFinishRecording(_ recordingOutput: SCRecordingOutput) {
        logMsg("recordingOutputDidFinishRecording")
        if let url = self.outputURL {
            completeOnce(with: .success(url))
        }
    }

    func recordingOutput(_ recordingOutput: SCRecordingOutput, didFailWithError error: Error) {
        logMsg("recordingOutput didFailWithError: \(error)")
        completeOnce(with: .failure(error))
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        logMsg("stream didStopWithError: \(error)")
        completeOnce(with: .failure(error))
    }
}

// MARK: - App Delegate & Recording Controller

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var hotkeyManager: HotkeyManager!
    private let selector = RegionSelector()
    private let recorder = RegionRecorder()

    private var isSelecting = false

    private let defaults = UserDefaults.standard
    private let presetKey = "HotkeyPreset"
    private let audioKey = "IncludeAudio"
    private let formatKey = "RecordingFormat"
    private let customSaveFolderKey = "CustomSaveFolder"
    private let didCompleteOnboardingKey = "DidCompleteOnboarding"

    private var onboardingFolderURL: URL?
    private weak var onboardingFolderLabel: NSTextField?

    private var currentPreset: HotkeyPreset {
        get {
            let raw = defaults.string(forKey: presetKey) ?? HotkeyPreset.cmdShift6.rawValue
            return HotkeyPreset(rawValue: raw) ?? .cmdShift6
        }
        set {
            defaults.set(newValue.rawValue, forKey: presetKey)
            hotkeyManager.register(preset: newValue)
            rebuildMenu()
        }
    }

    private var currentFormat: RecordingFormat {
        get {
            let raw = defaults.string(forKey: formatKey) ?? RecordingFormat.mp4.rawValue
            return RecordingFormat(rawValue: raw) ?? .mp4
        }
        set {
            defaults.set(newValue.rawValue, forKey: formatKey)
            rebuildMenu()
        }
    }

    private var includeAudio: Bool {
        get { defaults.bool(forKey: audioKey) }
        set { defaults.set(newValue, forKey: audioKey); rebuildMenu() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        logMsg("App launched")
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        updateStatusIcon(recording: false)

        hotkeyManager = HotkeyManager { [weak self] in
            self?.handleTrigger()
        }
        hotkeyManager.register(preset: currentPreset)

        rebuildMenu()

        if !defaults.bool(forKey: didCompleteOnboardingKey) {
            defaults.set(true, forKey: didCompleteOnboardingKey)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                self?.showFirstLaunchSetup()
            }
        }
    }

    private func updateStatusIcon(recording: Bool) {
        guard let button = statusItem.button else { return }
        if recording {
            let config = NSImage.SymbolConfiguration(paletteColors: [.systemRed])
            button.image = NSImage(systemSymbolName: "record.circle.fill", accessibilityDescription: "Recording")?
                .withSymbolConfiguration(config)
            button.title = " REC"
        } else {
            button.image = NSImage(systemSymbolName: "video.badge.plus", accessibilityDescription: "SnapRec")
            button.title = ""
        }
    }

    private func rebuildMenu() {
        let menu = NSMenu()
        let isRecording = recorder.isRecording

        if isRecording {
            let stopItem = NSMenuItem(
                title: "Stop Recording (\(currentPreset.shortLabel))",
                action: #selector(stopRecording),
                keyEquivalent: ""
            )
            stopItem.target = self
            menu.addItem(stopItem)
        } else {
            let startItem = NSMenuItem(
                title: "Drag to Record (\(currentPreset.shortLabel))",
                action: #selector(startSelection),
                keyEquivalent: ""
            )
            startItem.target = self
            menu.addItem(startItem)
        }

        menu.addItem(.separator())

        let audioItem = NSMenuItem(title: "Include Microphone Audio", action: #selector(toggleAudio), keyEquivalent: "")
        audioItem.target = self
        audioItem.state = includeAudio ? .on : .off
        menu.addItem(audioItem)

        let shortcutMenu = NSMenu()
        for preset in HotkeyPreset.allCases {
            let item = NSMenuItem(title: preset.label, action: #selector(selectPreset(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = preset.rawValue
            item.state = (preset == currentPreset) ? .on : .off
            shortcutMenu.addItem(item)
        }
        let shortcutRoot = NSMenuItem(title: "Shortcut", action: nil, keyEquivalent: "")
        shortcutRoot.submenu = shortcutMenu
        menu.addItem(shortcutRoot)

        let formatMenu = NSMenu()
        for fmt in RecordingFormat.allCases {
            let item = NSMenuItem(title: fmt.label, action: #selector(selectFormat(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = fmt.rawValue
            item.state = (fmt == currentFormat) ? .on : .off
            formatMenu.addItem(item)
        }
        let formatRoot = NSMenuItem(title: "Format (\(currentFormat.shortLabel))", action: nil, keyEquivalent: "")
        formatRoot.submenu = formatMenu
        menu.addItem(formatRoot)

        menu.addItem(.separator())

        let currentFolderName = saveDirectory().lastPathComponent
        let saveMenu = NSMenu()

        let chooseFolderItem = NSMenuItem(title: "Choose Folder...", action: #selector(chooseSaveFolder), keyEquivalent: "")
        chooseFolderItem.target = self
        saveMenu.addItem(chooseFolderItem)

        let resetFolderItem = NSMenuItem(title: "Reset to Desktop", action: #selector(resetSaveFolder), keyEquivalent: "")
        resetFolderItem.target = self
        resetFolderItem.isEnabled = (defaults.string(forKey: customSaveFolderKey) != nil)
        saveMenu.addItem(resetFolderItem)

        saveMenu.addItem(.separator())

        let openFolderItem = NSMenuItem(title: "Open Save Folder", action: #selector(openSaveFolder), keyEquivalent: "")
        openFolderItem.target = self
        saveMenu.addItem(openFolderItem)

        let saveRoot = NSMenuItem(title: "Save Location (\(currentFolderName))", action: nil, keyEquivalent: "")
        saveRoot.submenu = saveMenu
        menu.addItem(saveRoot)

        let permissionsMenu = NSMenu()
        let screenPermItem = NSMenuItem(
            title: "Screen Recording Settings...",
            action: #selector(openScreenRecordingSettings),
            keyEquivalent: ""
        )
        screenPermItem.target = self
        permissionsMenu.addItem(screenPermItem)

        let micPermItem = NSMenuItem(
            title: "Microphone Settings...",
            action: #selector(openMicrophoneSettings),
            keyEquivalent: ""
        )
        micPermItem.target = self
        permissionsMenu.addItem(micPermItem)

        let permissionsRoot = NSMenuItem(title: "Permissions", action: nil, keyEquivalent: "")
        permissionsRoot.submenu = permissionsMenu
        menu.addItem(permissionsRoot)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit SnapRec", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    @objc private func handleTrigger() {
        if recorder.isRecording {
            stopRecording()
        } else if isSelecting {
            selector.cancelSelection()
        } else {
            startSelection()
        }
    }

    @objc private func startSelection() {
        guard !recorder.isRecording, !isSelecting else { return }
        isSelecting = true

        selector.beginSelection { [weak self] appKitRect in
            guard let self = self else { return }
            self.isSelecting = false
            guard let rect = appKitRect else { return }
            self.startRecording(appKitRect: rect)
        }
    }

    private func startRecording(appKitRect: NSRect) {
        let format = currentFormat
        let finalOutputURL = makeOutputURL(format: format)
        let captureURL: URL
        let fileType: AVFileType

        if format == .gif {
            captureURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("snaprec-\(UUID().uuidString).mov")
            fileType = .mov
        } else {
            captureURL = finalOutputURL
            fileType = (format == .mp4) ? .mp4 : .mov
        }

        recorder.start(
            appKitRect: appKitRect,
            includeMic: includeAudio,
            outputURL: captureURL,
            fileType: fileType,
            onStarted: { [weak self] error in
                guard let self = self else { return }
                if let error = error {
                    let nsErr = error as NSError
                    if nsErr.domain == "com.apple.ScreenCaptureKit.SCStreamErrorDomain" && nsErr.code == -3801 {
                        self.showPermissionAlert()
                    } else {
                        self.showError(title: "Failed to start recording", message: error.localizedDescription)
                    }
                    self.updateStatusIcon(recording: false)
                    self.rebuildMenu()
                } else {
                    self.updateStatusIcon(recording: true)
                    self.rebuildMenu()
                }
            },
            onFinished: { [weak self] result in
                guard let self = self else { return }
                switch result {
                case .success(let recordedURL):
                    if format == .gif {
                        self.statusItem.button?.title = " GIF..."
                        Task {
                            do {
                                try await convertVideoToGIF(videoURL: recordedURL, gifURL: finalOutputURL)
                                try? FileManager.default.removeItem(at: recordedURL)
                                await MainActor.run {
                                    self.updateStatusIcon(recording: false)
                                    self.rebuildMenu()
                                    if FileManager.default.fileExists(atPath: finalOutputURL.path) {
                                        NSWorkspace.shared.activateFileViewerSelecting([finalOutputURL])
                                    }
                                }
                            } catch {
                                try? FileManager.default.removeItem(at: recordedURL)
                                await MainActor.run {
                                    self.updateStatusIcon(recording: false)
                                    self.rebuildMenu()
                                    self.showError(title: "GIF conversion failed", message: error.localizedDescription)
                                }
                            }
                        }
                    } else {
                        self.updateStatusIcon(recording: false)
                        self.rebuildMenu()
                        if FileManager.default.fileExists(atPath: recordedURL.path) {
                            NSWorkspace.shared.activateFileViewerSelecting([recordedURL])
                        }
                    }
                case .failure(let error):
                    self.updateStatusIcon(recording: false)
                    self.rebuildMenu()
                    let nsErr = error as NSError
                    if nsErr.domain == "com.apple.ScreenCaptureKit.SCStreamErrorDomain" && nsErr.code == -3801 {
                        // macOS already shows its own Screen Recording permission prompt; don't cover it with an alert
                        logMsg("Suppressing alert for TCC -3801 so macOS permission prompt stays visible")
                    } else {
                        self.showError(title: "Recording stopped with error", message: error.localizedDescription)
                    }
                }
            }
        )
    }

    @objc private func stopRecording() {
        recorder.stop()
    }

    private func showPermissionAlert() {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = "Screen Recording Permission Needed"
        alert.informativeText = "In System Settings → Privacy & Security → Screen & System Audio Recording, select SnapRec, click (−) to remove any old entry, then add/enable /Applications/SnapRec.app and reopen it."
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn {
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                NSWorkspace.shared.open(url)
            }
        }
    }

    private func showError(title: String, message: String) {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.runModal()
    }

    private func saveDirectory() -> URL {
        if let customPath = defaults.string(forKey: customSaveFolderKey) {
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: customPath, isDirectory: &isDir), isDir.boolValue {
                return URL(fileURLWithPath: customPath, isDirectory: true)
            }
        }
        return FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Desktop")
    }

    private func makeOutputURL(format: RecordingFormat) -> URL {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let timestamp = formatter.string(from: Date())
        let filename = "Screen Recording \(timestamp).\(format.ext)"
        return saveDirectory().appendingPathComponent(filename)
    }

    @objc private func toggleAudio() { includeAudio.toggle() }

    @objc private func selectPreset(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let preset = HotkeyPreset(rawValue: raw) {
            currentPreset = preset
        }
    }

    @objc private func selectFormat(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let format = RecordingFormat(rawValue: raw) {
            currentFormat = format
        }
    }

    @objc private func chooseSaveFolder() {
        NSApp.activate()
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = "Choose"
        panel.directoryURL = saveDirectory()
        if panel.runModal() == .OK, let url = panel.url {
            defaults.set(url.path, forKey: customSaveFolderKey)
            rebuildMenu()
        }
    }

    private func showFirstLaunchSetup() {
        NSApp.activate()
        onboardingFolderURL = nil

        let alert = NSAlert()
        alert.messageText = "Welcome to SnapRec"
        alert.informativeText = "Choose your default recording format and save folder. You can change these anytime from the menu bar."
        alert.addButton(withTitle: "Save & Start")
        alert.addButton(withTitle: "Use Defaults")

        let accessory = NSView(frame: NSRect(x: 0, y: 0, width: 340, height: 76))

        let formatTitle = NSTextField(labelWithString: "Format:")
        formatTitle.alignment = .right
        formatTitle.frame = NSRect(x: 0, y: 46, width: 64, height: 20)
        accessory.addSubview(formatTitle)

        let formatPopup = NSPopUpButton(frame: NSRect(x: 72, y: 42, width: 260, height: 26), pullsDown: false)
        for fmt in RecordingFormat.allCases {
            formatPopup.addItem(withTitle: fmt.label)
        }
        if let idx = RecordingFormat.allCases.firstIndex(of: currentFormat) {
            formatPopup.selectItem(at: idx)
        }
        accessory.addSubview(formatPopup)

        let folderTitle = NSTextField(labelWithString: "Folder:")
        folderTitle.alignment = .right
        folderTitle.frame = NSRect(x: 0, y: 10, width: 64, height: 20)
        accessory.addSubview(folderTitle)

        let folderLabel = NSTextField(labelWithString: saveDirectory().lastPathComponent)
        folderLabel.lineBreakMode = .byTruncatingMiddle
        folderLabel.frame = NSRect(x: 74, y: 10, width: 162, height: 20)
        accessory.addSubview(folderLabel)
        onboardingFolderLabel = folderLabel

        let chooseBtn = NSButton(title: "Choose...", target: self, action: #selector(pickOnboardingFolder))
        chooseBtn.bezelStyle = .rounded
        chooseBtn.frame = NSRect(x: 242, y: 5, width: 92, height: 28)
        accessory.addSubview(chooseBtn)

        alert.accessoryView = accessory

        if alert.runModal() == .alertFirstButtonReturn {
            let selectedIdx = formatPopup.indexOfSelectedItem
            if selectedIdx >= 0 && selectedIdx < RecordingFormat.allCases.count {
                currentFormat = RecordingFormat.allCases[selectedIdx]
            }
            if let chosenURL = onboardingFolderURL {
                defaults.set(chosenURL.path, forKey: customSaveFolderKey)
            }
            rebuildMenu()
        }

        onboardingFolderURL = nil
        onboardingFolderLabel = nil
    }

    @objc private func pickOnboardingFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = "Choose"
        panel.directoryURL = onboardingFolderURL ?? saveDirectory()
        if panel.runModal() == .OK, let url = panel.url {
            onboardingFolderURL = url
            onboardingFolderLabel?.stringValue = url.lastPathComponent
        }
    }

    @objc private func resetSaveFolder() {
        defaults.removeObject(forKey: customSaveFolderKey)
        rebuildMenu()

        if !defaults.bool(forKey: didCompleteOnboardingKey) {
            defaults.set(true, forKey: didCompleteOnboardingKey)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                self?.showFirstLaunchSetup()
            }
        }
    }

    @objc private func openSaveFolder() {
        NSWorkspace.shared.open(saveDirectory())
    }

    @objc private func openScreenRecordingSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func openMicrophoneSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func quitApp() {
        stopRecording()
        NSApp.terminate(nil)
    }
}

// MARK: - Entry Point

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
