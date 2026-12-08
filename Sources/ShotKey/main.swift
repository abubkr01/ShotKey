import AppKit
import Carbon
import CoreGraphics
import ImageIO
import ScreenCaptureKit
import UniformTypeIdentifiers
import ServiceManagement

private enum DefaultsKey {
    static let captureKey = "captureKey"
    static let captureModifiers = "captureModifiers"
    static let regionKey = "regionKey"
    static let regionModifiers = "regionModifiers"
    static let saveFolder = "saveFolder"
    static let imageFormat = "imageFormat"
    static let outputMode = "outputMode"
    static let hasLaunched = "hasLaunched"
}

enum OutputMode: String {
    case both, clipboardOnly, fileOnly

    var title: String {
        switch self {
        case .both: return "Save + Copy to Clipboard"
        case .clipboardOnly: return "Copy to Clipboard Only"
        case .fileOnly: return "Save to Folder Only"
        }
    }
}

struct Shortcut: Equatable {
    var keyCode: UInt32
    var modifiers: UInt32

    var readable: String {
        var parts: [String] = []
        if modifiers & UInt32(controlKey) != 0 { parts.append("⌃") }
        if modifiers & UInt32(optionKey) != 0 { parts.append("⌥") }
        if modifiers & UInt32(shiftKey) != 0 { parts.append("⇧") }
        if modifiers & UInt32(cmdKey) != 0 { parts.append("⌘") }
        parts.append(Self.keyName(keyCode))
        return parts.joined()
    }

    static func keyName(_ code: UInt32) -> String {
        let names: [UInt32: String] = [
            36: "↩", 48: "⇥", 49: "Space", 51: "⌫", 53: "Esc",
            115: "Home", 116: "Page Up", 117: "⌦", 119: "End", 121: "Page Down",
            123: "←", 124: "→", 125: "↓", 126: "↑",
            122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6",
            98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
            105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17", 79: "F18", 80: "F19"
        ]
        if let name = names[code] { return name }
        let chars: [UInt32: String] = [
            0:"A",1:"S",2:"D",3:"F",4:"H",5:"G",6:"Z",7:"X",8:"C",9:"V",11:"B",12:"Q",13:"W",14:"E",15:"R",16:"Y",17:"T",18:"1",19:"2",20:"3",21:"4",22:"6",23:"5",24:"=",25:"9",26:"7",27:"-",28:"8",29:"0",30:"]",31:"O",32:"U",33:"[",34:"I",35:"P",37:"L",38:"J",39:"'",40:"K",41:";",42:"\\",43:",",44:"/",45:"N",46:"M",47:".",50:"`"
        ]
        return chars[code] ?? "Key \(code)"
    }

    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var result: UInt32 = 0
        if flags.contains(.command) { result |= UInt32(cmdKey) }
        if flags.contains(.option) { result |= UInt32(optionKey) }
        if flags.contains(.control) { result |= UInt32(controlKey) }
        if flags.contains(.shift) { result |= UInt32(shiftKey) }
        return result
    }

    var menuKeyEquivalent: String {
        switch keyCode {
        case 0: return "a"
        case 1: return "s"
        case 2: return "d"
        case 3: return "f"
        case 4: return "h"
        case 5: return "g"
        case 6: return "z"
        case 7: return "x"
        case 8: return "c"
        case 9: return "v"
        case 11: return "b"
        case 12: return "q"
        case 13: return "w"
        case 14: return "e"
        case 15: return "r"
        case 16: return "y"
        case 17: return "t"
        case 18: return "1"
        case 19: return "2"
        case 20: return "3"
        case 21: return "4"
        case 22: return "6"
        case 23: return "5"
        case 24: return "="
        case 25: return "9"
        case 26: return "7"
        case 27: return "-"
        case 28: return "8"
        case 29: return "0"
        case 31: return "o"
        case 32: return "u"
        case 34: return "i"
        case 35: return "p"
        case 37: return "l"
        case 38: return "j"
        case 40: return "k"
        case 45: return "n"
        case 46: return "m"
        case 96: return String(utf16CodeUnits: [unichar(NSF5FunctionKey)], count: 1)
        case 97: return String(utf16CodeUnits: [unichar(NSF6FunctionKey)], count: 1)
        case 98: return String(utf16CodeUnits: [unichar(NSF7FunctionKey)], count: 1)
        case 99: return String(utf16CodeUnits: [unichar(NSF3FunctionKey)], count: 1)
        case 100: return String(utf16CodeUnits: [unichar(NSF8FunctionKey)], count: 1)
        case 101: return String(utf16CodeUnits: [unichar(NSF9FunctionKey)], count: 1)
        case 109: return String(utf16CodeUnits: [unichar(NSF10FunctionKey)], count: 1)
        case 103: return String(utf16CodeUnits: [unichar(NSF11FunctionKey)], count: 1)
        case 111: return String(utf16CodeUnits: [unichar(NSF12FunctionKey)], count: 1)
        case 118: return String(utf16CodeUnits: [unichar(NSF4FunctionKey)], count: 1)
        case 120: return String(utf16CodeUnits: [unichar(NSF2FunctionKey)], count: 1)
        case 122: return String(utf16CodeUnits: [unichar(NSF1FunctionKey)], count: 1)
        default:
            let name = Self.keyName(keyCode).lowercased()
            return name.count == 1 ? name : ""
        }
    }

    var modifierFlags: NSEvent.ModifierFlags {
        var result: NSEvent.ModifierFlags = []
        if modifiers & UInt32(cmdKey) != 0 { result.insert(.command) }
        if modifiers & UInt32(optionKey) != 0 { result.insert(.option) }
        if modifiers & UInt32(controlKey) != 0 { result.insert(.control) }
        if modifiers & UInt32(shiftKey) != 0 { result.insert(.shift) }
        return result
    }

    func apply(to item: NSMenuItem) {
        let key = menuKeyEquivalent
        if !key.isEmpty {
            item.keyEquivalent = key
            item.keyEquivalentModifierMask = modifierFlags
        }
        item.toolTip = readable
    }
}

final class Preferences {
    static let shared = Preferences()
    private let defaults = UserDefaults.standard

    var notificationSoundEnabled: Bool {
        get { defaults.object(forKey: "notificationSoundEnabled") == nil ? true : defaults.bool(forKey: "notificationSoundEnabled") }
        set { defaults.set(newValue, forKey: "notificationSoundEnabled") }
    }

    var captureShortcut: Shortcut {
        get {
            let key = defaults.object(forKey: DefaultsKey.captureKey) == nil ? 19 : UInt32(defaults.integer(forKey: DefaultsKey.captureKey)) // 19 = 2 (⌥2)
            let mods = defaults.object(forKey: DefaultsKey.captureModifiers) == nil ? UInt32(optionKey) : UInt32(defaults.integer(forKey: DefaultsKey.captureModifiers))
            return Shortcut(keyCode: key, modifiers: mods)
        }
        set {
            defaults.set(Int(newValue.keyCode), forKey: DefaultsKey.captureKey)
            defaults.set(Int(newValue.modifiers), forKey: DefaultsKey.captureModifiers)
        }
    }

    var regionShortcut: Shortcut {
        get {
            let key = defaults.object(forKey: DefaultsKey.regionKey) == nil ? 18 : UInt32(defaults.integer(forKey: DefaultsKey.regionKey)) // 18 = 1 (⌥1)
            let mods = defaults.object(forKey: DefaultsKey.regionModifiers) == nil ? UInt32(optionKey) : UInt32(defaults.integer(forKey: DefaultsKey.regionModifiers))
            return Shortcut(keyCode: key, modifiers: mods)
        }
        set {
            defaults.set(Int(newValue.keyCode), forKey: DefaultsKey.regionKey)
            defaults.set(Int(newValue.modifiers), forKey: DefaultsKey.regionModifiers)
        }
    }

    var clipboardShortcut: Shortcut {
        get { Shortcut(keyCode: UInt32(defaults.object(forKey: "clipboardKey") as? Int ?? 20), // 20 = 3 (⌥3)
                       modifiers: UInt32(defaults.object(forKey: "clipboardModifiers") as? Int ?? Int(optionKey))) }
        set { defaults.set(Int(newValue.keyCode), forKey: "clipboardKey"); defaults.set(Int(newValue.modifiers), forKey: "clipboardModifiers") }
    }

    var colorPickerShortcut: Shortcut {
        get { Shortcut(keyCode: UInt32(defaults.object(forKey: "colorPickerKey") as? Int ?? 8), // 8 = C (⌥⇧C)
                       modifiers: UInt32(defaults.object(forKey: "colorPickerModifiers") as? Int ?? Int(optionKey | shiftKey))) }
        set { defaults.set(Int(newValue.keyCode), forKey: "colorPickerKey"); defaults.set(Int(newValue.modifiers), forKey: "colorPickerModifiers") }
    }

    var ocrShortcut: Shortcut {
        get { Shortcut(keyCode: UInt32(defaults.object(forKey: "ocrKey") as? Int ?? 31), // 31 = O (⌥⇧O)
                       modifiers: UInt32(defaults.object(forKey: "ocrModifiers") as? Int ?? Int(optionKey | shiftKey))) }
        set { defaults.set(Int(newValue.keyCode), forKey: "ocrKey"); defaults.set(Int(newValue.modifiers), forKey: "ocrModifiers") }
    }

    var historyShortcut: Shortcut {
        get {
            let key = defaults.object(forKey: "historyKey") == nil ? 4 : UInt32(defaults.integer(forKey: "historyKey")) // 4 = H (⌘⇧H)
            let mods = defaults.object(forKey: "historyModifiers") == nil ? UInt32(cmdKey | shiftKey) : UInt32(defaults.integer(forKey: "historyModifiers"))
            return Shortcut(keyCode: key, modifiers: mods)
        }
        set {
            defaults.set(Int(newValue.keyCode), forKey: "historyKey")
            defaults.set(Int(newValue.modifiers), forKey: "historyModifiers")
        }
    }

    var quickSelectionOutputMode: OutputMode {
        get { OutputMode(rawValue: defaults.string(forKey: "quickSelectionOutputMode") ?? "both") ?? .both }
        set { defaults.set(newValue.rawValue, forKey: "quickSelectionOutputMode") }
    }

    var clipboardOutputMode: OutputMode {
        get { OutputMode(rawValue: defaults.string(forKey: "clipboardOutputMode") ?? "clipboardOnly") ?? .clipboardOnly }
        set { defaults.set(newValue.rawValue, forKey: "clipboardOutputMode") }
    }

    var saveFolder: URL {
        get {
            if let path = defaults.string(forKey: DefaultsKey.saveFolder) { return URL(fileURLWithPath: path, isDirectory: true) }
            return FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first!
        }
        set { defaults.set(newValue.path, forKey: DefaultsKey.saveFolder) }
    }

    var imageFormat: String {
        get { defaults.string(forKey: DefaultsKey.imageFormat) ?? "png" }
        set { defaults.set(newValue, forKey: DefaultsKey.imageFormat) }
    }

    var outputMode: OutputMode {
        get { OutputMode(rawValue: defaults.string(forKey: DefaultsKey.outputMode) ?? "both") ?? .both }
        set { defaults.set(newValue.rawValue, forKey: DefaultsKey.outputMode) }
    }
}

private enum CaptureError: LocalizedError {
    case permissionDenied, noDisplay, captureFailed, saveFailed
    var errorDescription: String? {
        switch self {
        case .permissionDenied: return "Screen Recording permission is required."
        case .noDisplay: return "No display was found under the pointer."
        case .captureFailed: return "macOS could not capture the screen."
        case .saveFailed: return "The screenshot could not be saved."
        }
    }
}

final class CaptureService {
    static let shared = CaptureService()

    func ensurePermission(prompt: Bool = true) -> Bool {
        if CGPreflightScreenCaptureAccess() { return true }
        return prompt ? CGRequestScreenCaptureAccess() : false
    }

    func displayUnderPointer() -> CGDirectDisplayID? {
        guard let point = CGEvent(source: nil)?.location else { return nil }
        var count: UInt32 = 0
        CGGetActiveDisplayList(0, nil, &count)
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetActiveDisplayList(count, &displays, &count)
        return displays.first { CGDisplayBounds($0).contains(point) }
    }

    func captureDisplayUnderPointer() {
        guard !EditorSession.shared.isActive, !GlobalUtilitySession.shared.isActive else { return }
        guard let displayID = displayUnderPointer() else { AppDelegate.shared?.showError(CaptureError.noDisplay); return }
        Task {
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
                guard let display = content.displays.first(where: { $0.displayID == displayID }) else { throw CaptureError.noDisplay }
                let filter = SCContentFilter(display: display, excludingApplications: [], exceptingWindows: [])
                let configuration = SCStreamConfiguration()
                let dimensions = EditorSession.displayPixelDimensions(displayID: displayID, display: display)
                configuration.width = dimensions.width
                configuration.height = dimensions.height
                configuration.showsCursor = false
                configuration.capturesAudio = false
                let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
                deliver(image)
            } catch { handleCaptureFailure(error) }
        }
    }

    private func handleCaptureFailure(_ error: Error) {
        if !CGPreflightScreenCaptureAccess() {
            _ = CGRequestScreenCaptureAccess()
            AppDelegate.shared?.showError(CaptureError.permissionDenied)
        } else {
            AppDelegate.shared?.showError(error)
        }
    }

    func deliver(_ image: CGImage) {
        DispatchQueue.main.async { [self] in deliverOnMain(image) }
    }

    @discardableResult func deliverOnMain(_ image: CGImage, mode override: OutputMode? = nil) -> Bool {
        let prefs = Preferences.shared
        let mode = override ?? prefs.outputMode
        var copied = false
        let point = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(point) } ?? NSScreen.main
        let scale = screen?.backingScaleFactor ?? (image.width > 2000 ? 2.0 : 1.0)

        if mode != .fileOnly {
            let representation = NSBitmapImageRep(cgImage: image)
            representation.size = NSSize(width: CGFloat(image.width) / scale, height: CGFloat(image.height) / scale)
            if let png = representation.representation(using: .png, properties: [:]) {
                let pasteboard = NSPasteboard.general
                pasteboard.clearContents()
                copied = pasteboard.setData(png, forType: .png)
            }
        }

        if mode == .clipboardOnly {
            if copied { AppDelegate.shared?.captureDidCopy() }
            else { AppDelegate.shared?.showErrorMessage("The screenshot could not be copied to the clipboard.") }
            return copied
        }

        let folder = prefs.saveFolder
        do { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        catch { AppDelegate.shared?.showError(error); return false }

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss.SSS"
        let ext = prefs.imageFormat == "jpg" ? "jpg" : "png"
        let url = folder.appendingPathComponent("Screenshot \(formatter.string(from: Date())).\(ext)")
        let type = ext == "jpg" ? UTType.jpeg : UTType.png
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil) else {
            AppDelegate.shared?.showError(CaptureError.saveFailed); return false
        }
        var properties: [CFString: Any] = [:]
        if ext == "jpg" {
            properties[kCGImageDestinationLossyCompressionQuality] = 0.94
        }
        let dpi = 72.0 * scale
        properties[kCGImagePropertyDPIWidth] = dpi
        properties[kCGImagePropertyDPIHeight] = dpi
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { AppDelegate.shared?.showError(CaptureError.saveFailed); return false }
        AppDelegate.shared?.captureDidSave(url, copied: copied)
        return true
    }
}

private final class HotKeyManager {
    static let shared = HotKeyManager()
    private var captureRef: EventHotKeyRef?
    private var regionRef: EventHotKeyRef?
    private var clipboardRef: EventHotKeyRef?
    private var colorPickerRef: EventHotKeyRef?
    private var ocrRef: EventHotKeyRef?
    private var historyRef: EventHotKeyRef?
    private var handler: EventHandlerRef?

    func install() {
        if handler == nil {
            var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetApplicationEventTarget(), { _, event, _ -> OSStatus in
                var hotKeyID = EventHotKeyID()
                GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
                DispatchQueue.main.async {
                    if hotKeyID.id == 1 { CaptureService.shared.captureDisplayUnderPointer() }
                    if hotKeyID.id == 2 { SelectionCoordinator.shared.begin() }
                    if hotKeyID.id == 3 { EditorSession.shared.openClipboard() }
                    if hotKeyID.id == 4 { GlobalUtilitySession.shared.begin(.picker) }
                    if hotKeyID.id == 5 { GlobalUtilitySession.shared.begin(.ocr) }
                    if hotKeyID.id == 8 { AppDelegate.shared?.openHistoryGallery() }
                }
                return noErr
            }, 1, &type, nil, &handler)
        }
        reload()
    }

    func reload() {
        if let captureRef { UnregisterEventHotKey(captureRef) }
        if let regionRef { UnregisterEventHotKey(regionRef) }
        if let clipboardRef { UnregisterEventHotKey(clipboardRef) }
        if let colorPickerRef { UnregisterEventHotKey(colorPickerRef) }
        if let ocrRef { UnregisterEventHotKey(ocrRef) }
        if let historyRef { UnregisterEventHotKey(historyRef) }

        let signature: OSType = 0x53484B59 // SHKY
        let captureID = EventHotKeyID(signature: signature, id: 1)
        let regionID = EventHotKeyID(signature: signature, id: 2)
        let capture = Preferences.shared.captureShortcut
        let region = Preferences.shared.regionShortcut
        let captureStatus = RegisterEventHotKey(capture.keyCode, capture.modifiers, captureID, GetApplicationEventTarget(), 0, &captureRef)
        let regionStatus = RegisterEventHotKey(region.keyCode, region.modifiers, regionID, GetApplicationEventTarget(), 0, &regionRef)

        let clipboard = Preferences.shared.clipboardShortcut
        let clipboardStatus = RegisterEventHotKey(clipboard.keyCode, clipboard.modifiers,
            EventHotKeyID(signature: signature, id: 3), GetApplicationEventTarget(), 0, &clipboardRef)

        let picker = Preferences.shared.colorPickerShortcut
        let pickerStatus = RegisterEventHotKey(picker.keyCode, picker.modifiers,
            EventHotKeyID(signature: signature, id: 4), GetApplicationEventTarget(), 0, &colorPickerRef)

        let ocr = Preferences.shared.ocrShortcut
        let ocrStatus = RegisterEventHotKey(ocr.keyCode, ocr.modifiers,
            EventHotKeyID(signature: signature, id: 5), GetApplicationEventTarget(), 0, &ocrRef)

        let history = Preferences.shared.historyShortcut
        let historyStatus = RegisterEventHotKey(history.keyCode, history.modifiers,
            EventHotKeyID(signature: signature, id: 8), GetApplicationEventTarget(), 0, &historyRef)

        if [captureStatus, regionStatus, clipboardStatus, pickerStatus, ocrStatus, historyStatus].contains(where: { $0 != noErr }) {
            AppDelegate.shared?.showErrorMessage("One shortcut is already used by macOS or another app. Choose a different shortcut in Settings.")
        }
        AppDelegate.shared?.refreshMenu()
    }
}

private final class ShortcutRecorderButton: NSButton {
    var onChange: ((Shortcut) -> Void)?
    private(set) var shortcut: Shortcut
    private var recording = false

    init(shortcut: Shortcut) {
        self.shortcut = shortcut
        super.init(frame: .zero)
        bezelStyle = .rounded
        updateTitle()
        target = self
        action = #selector(toggleRecording)
    }

    required init?(coder: NSCoder) { fatalError() }

    @objc private func toggleRecording() {
        recording.toggle()
        title = recording ? "Press shortcut…" : shortcut.readable
        window?.makeFirstResponder(recording ? self : nil)
    }

    override func keyDown(with event: NSEvent) {
        guard recording else { super.keyDown(with: event); return }
        if event.keyCode == 53 { recording = false; updateTitle(); return }
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        if flags.isEmpty {
            NSSound.beep()
            return
        }
        shortcut = Shortcut(keyCode: UInt32(event.keyCode), modifiers: Shortcut.carbonModifiers(from: flags))
        recording = false
        updateTitle()
        onChange?(shortcut)
    }

    override func resignFirstResponder() -> Bool { recording = false; updateTitle(); return super.resignFirstResponder() }
    private func updateTitle() { title = shortcut.readable }
}

private final class FlippedSettingsView: NSView {
    override var isFlipped: Bool { true }
}

final class SettingsWindowController: NSWindowController {
    private let captureButton = ShortcutRecorderButton(shortcut: Preferences.shared.captureShortcut)
    private let regionButton = ShortcutRecorderButton(shortcut: Preferences.shared.regionShortcut)
    private let clipboardButton = ShortcutRecorderButton(shortcut: Preferences.shared.clipboardShortcut)
    private let colorPickerButton = ShortcutRecorderButton(shortcut: Preferences.shared.colorPickerShortcut)
    private let ocrButton = ShortcutRecorderButton(shortcut: Preferences.shared.ocrShortcut)
    private let historyButton = ShortcutRecorderButton(shortcut: Preferences.shared.historyShortcut)

    private let folderLabel = NSTextField(labelWithString: "")
    private let formatPopup = NSPopUpButton()
    private let outputPopup = NSPopUpButton()
    private let quickOutputPopup = NSPopUpButton()
    private let clipboardOutputPopup = NSPopUpButton()
    private let loginCheckbox = NSButton(checkboxWithTitle: "Launch ShotKey at Login", target: nil, action: nil)
    private let notificationSoundCheckbox = NSButton(checkboxWithTitle: "Play sound on screenshot & copy", target: nil, action: nil)

    init() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 490, height: 530),
                              styleMask: [.titled, .closable, .miniaturizable],
                              backing: .buffered, defer: false)
        window.title = "ShotKey Settings"
        super.init(window: window)
        setupUI()
    }

    required init?(coder: NSCoder) { fatalError() }

    func show() {
        updateFolderLabel()
        updateSoundUI()
        window?.center()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func setupUI() {
        guard let content = window?.contentView else { return }

        let icon = NSImageView(image: NSImage(named: NSImage.applicationIconName) ?? NSImage())
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.widthAnchor.constraint(equalToConstant: 48).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 48).isActive = true

        let title = NSTextField(labelWithString: "ShotKey")
        title.font = .systemFont(ofSize: 18, weight: .bold)
        let subtitle = NSTextField(labelWithString: "Instant high-resolution screenshots & annotation tools")
        subtitle.textColor = .secondaryLabelColor

        let headerText = NSStackView(views: [title, subtitle])
        headerText.orientation = .vertical
        headerText.alignment = .leading
        headerText.spacing = 2

        let header = NSStackView(views: [icon, headerText])
        header.orientation = .horizontal
        header.alignment = .centerY
        header.spacing = 14

        captureButton.onChange = { shortcut in
            Preferences.shared.captureShortcut = shortcut
            HotKeyManager.shared.reload()
        }
        regionButton.onChange = { shortcut in
            Preferences.shared.regionShortcut = shortcut
            HotKeyManager.shared.reload()
        }
        clipboardButton.onChange = { shortcut in
            Preferences.shared.clipboardShortcut = shortcut
            HotKeyManager.shared.reload()
        }
        colorPickerButton.onChange = { shortcut in
            Preferences.shared.colorPickerShortcut = shortcut
            HotKeyManager.shared.reload()
        }
        ocrButton.onChange = { shortcut in
            Preferences.shared.ocrShortcut = shortcut
            HotKeyManager.shared.reload()
        }
        historyButton.onChange = { shortcut in
            Preferences.shared.historyShortcut = shortcut
            HotKeyManager.shared.reload()
        }

        let shortcutGrid = NSGridView(views: [
            [NSTextField(labelWithString: "Display under pointer"), captureButton, NSButton(title: "Try", target: self, action: #selector(tryDisplayCapture))],
            [NSTextField(labelWithString: "Freeze & edit"), regionButton, NSButton(title: "Try", target: self, action: #selector(tryRegionCapture))],
            [NSTextField(labelWithString: "Screenshot gallery window"), historyButton, NSButton(title: "Try", target: self, action: #selector(tryHistory))],
            [NSTextField(labelWithString: "Edit clipboard image"), clipboardButton, NSButton(title: "Try", target: self, action: #selector(tryClipboard))],
            [NSTextField(labelWithString: "Pick screen color"), colorPickerButton, NSButton(title: "Try", target: self, action: #selector(tryColorPicker))],
            [NSTextField(labelWithString: "Copy screen text (OCR)"), ocrButton, NSButton(title: "Try", target: self, action: #selector(tryOCR))]
        ])
        shortcutGrid.rowSpacing = 12
        shortcutGrid.columnSpacing = 20
        shortcutGrid.column(at: 0).xPlacement = .leading
        shortcutGrid.column(at: 1).width = 170
        shortcutGrid.column(at: 2).width = 52

        folderLabel.lineBreakMode = .byTruncatingMiddle
        folderLabel.textColor = .secondaryLabelColor
        let chooseButton = NSButton(title: "Choose Folder…", target: self, action: #selector(chooseFolder))
        let folderRow = NSStackView(views: [folderLabel, chooseButton])
        folderRow.orientation = .horizontal
        folderRow.spacing = 12
        folderLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        formatPopup.addItems(withTitles: ["PNG", "JPEG"])
        formatPopup.selectItem(withTitle: Preferences.shared.imageFormat == "jpg" ? "JPEG" : "PNG")
        formatPopup.target = self
        formatPopup.action = #selector(formatChanged)
        let formatRow = NSStackView(views: [NSTextField(labelWithString: "Image format"), formatPopup, NSView()])
        formatRow.orientation = .horizontal
        formatRow.spacing = 18

        outputPopup.addItems(withTitles: [OutputMode.both.title, OutputMode.clipboardOnly.title, OutputMode.fileOnly.title])
        outputPopup.selectItem(withTitle: Preferences.shared.outputMode.title)
        outputPopup.target = self
        outputPopup.action = #selector(outputModeChanged)
        let outputRow = NSStackView(views: [NSTextField(labelWithString: "After capture"), outputPopup, NSView()])
        outputRow.orientation = .horizontal
        outputRow.spacing = 18

        quickOutputPopup.addItems(withTitles: [OutputMode.both.title, OutputMode.clipboardOnly.title, OutputMode.fileOnly.title])
        quickOutputPopup.selectItem(withTitle: Preferences.shared.quickSelectionOutputMode.title)
        quickOutputPopup.target = self; quickOutputPopup.action = #selector(quickOutputChanged)
        let quickOutputRow = NSStackView(views: [NSTextField(labelWithString: "Quick selection"), quickOutputPopup])
        quickOutputRow.spacing = 18

        clipboardOutputPopup.addItems(withTitles: [OutputMode.both.title, OutputMode.clipboardOnly.title, OutputMode.fileOnly.title])
        clipboardOutputPopup.selectItem(withTitle: Preferences.shared.clipboardOutputMode.title)
        clipboardOutputPopup.target = self; clipboardOutputPopup.action = #selector(clipboardOutputChanged)
        let clipboardOutputRow = NSStackView(views: [NSTextField(labelWithString: "Clipboard edits"), clipboardOutputPopup])
        clipboardOutputRow.spacing = 18

        loginCheckbox.state = SMAppService.mainApp.status == .enabled ? .on : .off
        loginCheckbox.target = self
        loginCheckbox.action = #selector(loginChanged)

        notificationSoundCheckbox.state = Preferences.shared.notificationSoundEnabled ? .on : .off
        notificationSoundCheckbox.target = self
        notificationSoundCheckbox.action = #selector(notificationSoundToggled)

        let note = NSTextField(wrappingLabelWithString: "Freeze & edit starts with quick selection: drag and release to export immediately. Choose any editing tool to keep working, then export with Command+Enter or the save icon. Escape hides and preserves the edit.")
        note.textColor = .secondaryLabelColor
        note.font = .systemFont(ofSize: 12)

        let shortcutsLabel = sectionLabel("SHORTCUTS")
        let destinationLabel = sectionLabel("SAVE LOCATION")
        let soundLabel = sectionLabel("SOUND EFFECTS")
        let stack = NSStackView(views: [
            header,
            shortcutsLabel,
            shortcutGrid,
            destinationLabel,
            folderRow,
            formatRow,
            outputRow,
            quickOutputRow,
            clipboardOutputRow,
            soundLabel,
            notificationSoundCheckbox,
            loginCheckbox,
            note
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 16
        stack.setCustomSpacing(26, after: header)
        stack.setCustomSpacing(8, after: shortcutsLabel)
        stack.setCustomSpacing(26, after: shortcutGrid)
        stack.setCustomSpacing(8, after: destinationLabel)
        stack.setCustomSpacing(26, after: clipboardOutputRow)
        stack.setCustomSpacing(8, after: soundLabel)

        let scrollView = NSScrollView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        content.addSubview(scrollView)

        let scrollContainer = FlippedSettingsView()
        scrollContainer.translatesAutoresizingMaskIntoConstraints = false
        scrollView.documentView = scrollContainer

        stack.translatesAutoresizingMaskIntoConstraints = false
        scrollContainer.addSubview(stack)

        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: content.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: content.bottomAnchor),

            scrollContainer.leadingAnchor.constraint(equalTo: scrollView.contentView.leadingAnchor),
            scrollContainer.trailingAnchor.constraint(equalTo: scrollView.contentView.trailingAnchor),
            scrollContainer.topAnchor.constraint(equalTo: scrollView.contentView.topAnchor),

            stack.leadingAnchor.constraint(equalTo: scrollContainer.leadingAnchor, constant: 34),
            stack.trailingAnchor.constraint(equalTo: scrollContainer.trailingAnchor, constant: -34),
            stack.topAnchor.constraint(equalTo: scrollContainer.topAnchor, constant: 28),
            stack.bottomAnchor.constraint(equalTo: scrollContainer.bottomAnchor, constant: -28),

            folderRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
            note.widthAnchor.constraint(equalTo: stack.widthAnchor)
        ])
        updateFolderLabel()
    }

    private func sectionLabel(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: 11, weight: .semibold)
        label.textColor = .secondaryLabelColor
        return label
    }

    private func updateFolderLabel() { folderLabel.stringValue = Preferences.shared.saveFolder.path }

    func updateSoundUI() {
        notificationSoundCheckbox.state = Preferences.shared.notificationSoundEnabled ? .on : .off
    }

    @objc private func notificationSoundToggled() {
        Preferences.shared.notificationSoundEnabled = notificationSoundCheckbox.state == .on
        AppDelegate.shared?.refreshMenu()
    }

    @objc private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "Choose"
        if panel.runModal() == .OK, let url = panel.url {
            Preferences.shared.saveFolder = url
            updateFolderLabel()
        }
    }

    @objc private func formatChanged() {
        Preferences.shared.imageFormat = formatPopup.titleOfSelectedItem == "JPEG" ? "jpg" : "png"
    }

    @objc private func outputModeChanged() {
        switch outputPopup.indexOfSelectedItem {
        case 0: Preferences.shared.outputMode = .both
        case 1: Preferences.shared.outputMode = .clipboardOnly
        case 2: Preferences.shared.outputMode = .fileOnly
        default: break
        }
    }

    @objc private func quickOutputChanged() {
        switch quickOutputPopup.indexOfSelectedItem {
        case 0: Preferences.shared.quickSelectionOutputMode = .both
        case 1: Preferences.shared.quickSelectionOutputMode = .clipboardOnly
        case 2: Preferences.shared.quickSelectionOutputMode = .fileOnly
        default: break
        }
    }

    @objc private func clipboardOutputChanged() {
        switch clipboardOutputPopup.indexOfSelectedItem {
        case 0: Preferences.shared.clipboardOutputMode = .both
        case 1: Preferences.shared.clipboardOutputMode = .clipboardOnly
        case 2: Preferences.shared.clipboardOutputMode = .fileOnly
        default: break
        }
    }

    @objc private func tryDisplayCapture() { CaptureService.shared.captureDisplayUnderPointer() }
    @objc private func tryRegionCapture() { SelectionCoordinator.shared.begin() }
    @objc private func tryHistory() { AppDelegate.shared?.openHistoryGallery() }
    @objc private func tryClipboard() { EditorSession.shared.openClipboard() }
    @objc private func tryColorPicker() { GlobalUtilitySession.shared.begin(.picker) }
    @objc private func tryOCR() { GlobalUtilitySession.shared.begin(.ocr) }

    @objc private func loginChanged() {
        do {
            if loginCheckbox.state == .on { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
        } catch {
            loginCheckbox.state = SMAppService.mainApp.status == .enabled ? .on : .off
            AppDelegate.shared?.showErrorMessage("Launch at Login could not be changed: \(error.localizedDescription)")
        }
    }
}

private extension OutputMode {
    static let allCasesForMenu: [OutputMode] = [.both, .clipboardOnly, .fileOnly]
}

private final class SelectionCoordinator {
    static let shared = SelectionCoordinator()
    func begin() { EditorSession.shared.toggle() }
}

private final class ToastPanel: NSPanel {
    init(message: String, screen: NSScreen?, color: NSColor? = nil) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 330, height: 58), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .floating
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        ignoresMouseEvents = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let effect = NSVisualEffectView(frame: contentView!.bounds)
        effect.material = .hudWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = 13
        effect.layer?.masksToBounds = true
        let label = NSTextField(labelWithString: message)
        label.font = .systemFont(ofSize: 14, weight: .semibold)
        label.textColor = .labelColor
        label.alignment = .center

        if let color = color {
            let colorBox = NSView(frame: NSRect(x: 0, y: 0, width: 22, height: 22))
            colorBox.wantsLayer = true
            colorBox.layer?.cornerRadius = 5
            colorBox.layer?.backgroundColor = color.cgColor
            colorBox.layer?.borderColor = NSColor.white.withAlphaComponent(0.6).cgColor
            colorBox.layer?.borderWidth = 1.5

            let stack = NSStackView(views: [colorBox, label])
            stack.orientation = .horizontal
            stack.spacing = 10
            stack.alignment = .centerY
            stack.translatesAutoresizingMaskIntoConstraints = false
            effect.addSubview(stack)
            NSLayoutConstraint.activate([
                stack.centerXAnchor.constraint(equalTo: effect.centerXAnchor),
                stack.centerYAnchor.constraint(equalTo: effect.centerYAnchor)
            ])
        } else {
            label.translatesAutoresizingMaskIntoConstraints = false
            effect.addSubview(label)
            NSLayoutConstraint.activate([
                label.centerXAnchor.constraint(equalTo: effect.centerXAnchor),
                label.centerYAnchor.constraint(equalTo: effect.centerYAnchor)
            ])
        }
        contentView = effect
        if let targetScreen = screen ?? NSScreen.main {
            let screenRect = targetScreen.visibleFrame
            let x = screenRect.midX - 165
            let y = screenRect.minY + 70
            setFrameOrigin(NSPoint(x: x, y: y))
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    static private(set) var shared: AppDelegate?
    private var statusItem: NSStatusItem!
    private var settings: SettingsWindowController!
    private var toast: ToastPanel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Self.shared = self
        NSApp.setActivationPolicy(.accessory)
        installMainMenu()
        settings = SettingsWindowController()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "viewfinder.circle.fill", accessibilityDescription: "ShotKey")
            button.toolTip = "ShotKey"
        }
        refreshMenu()
        HotKeyManager.shared.install()
        if !UserDefaults.standard.bool(forKey: DefaultsKey.hasLaunched) {
            UserDefaults.standard.set(true, forKey: DefaultsKey.hasLaunched)
            settings.show()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if let win = HistoryWindowController.shared.window, win.isVisible {
            win.makeKeyAndOrderFront(nil)
            return true
        }
        return true
    }

    private func installMainMenu() {
        let mainMenu = NSMenu()
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
        settingsItem.target = self
        appMenu.addItem(settingsItem)
        appMenu.addItem(.separator())
        let quitItem = NSMenuItem(title: "Quit ShotKey", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        appMenu.addItem(quitItem)
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)
        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(NSMenuItem(title: "Undo", action: Selector(("undo:")), keyEquivalent: "z"))
        let redo = NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(redo)
        editMenu.addItem(.separator())
        editMenu.addItem(NSMenuItem(title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        editMenu.addItem(NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        editMenu.addItem(NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        editMenu.addItem(NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)
        NSApp.mainMenu = mainMenu
    }

    func refreshMenu() {
        guard statusItem != nil else { return }
        let menu = NSMenu()

        // 1. Screenshot Capture
        let capture = NSMenuItem(title: "Capture Display Under Pointer", action: #selector(captureDisplay), keyEquivalent: "")
        Preferences.shared.captureShortcut.apply(to: capture)
        let region = NSMenuItem(title: "Freeze Screen & Edit", action: #selector(captureRegion), keyEquivalent: "")
        Preferences.shared.regionShortcut.apply(to: region)
        menu.addItem(capture)
        menu.addItem(region)

        let historyGallery = NSMenuItem(title: "Screenshot History Gallery...", action: #selector(openHistoryGallery), keyEquivalent: "")
        Preferences.shared.historyShortcut.apply(to: historyGallery)
        historyGallery.image = NSImage(systemSymbolName: "photo.stack", accessibilityDescription: nil)
        menu.addItem(historyGallery)

        let clipboardItem = NSMenuItem(title: "Edit Clipboard Image", action: #selector(editClipboard), keyEquivalent: "")
        Preferences.shared.clipboardShortcut.apply(to: clipboardItem)
        menu.addItem(clipboardItem)

        let lastEdit = NSMenuItem(title: "Open Last Edit", action: #selector(openLastEdit), keyEquivalent: "")
        lastEdit.isEnabled = EditorSession.shared.hasLastEdit
        menu.addItem(lastEdit)
        let discardEdit = NSMenuItem(title: "Discard Last Edit", action: #selector(discardLastEdit), keyEquivalent: "")
        discardEdit.isEnabled = EditorSession.shared.hasLastEdit
        menu.addItem(discardEdit)

        menu.addItem(.separator())

        // 2. Utility tools
        let pickerItem = NSMenuItem(title: "Pick Screen Color", action: #selector(pickColor), keyEquivalent: "")
        Preferences.shared.colorPickerShortcut.apply(to: pickerItem)
        menu.addItem(pickerItem)

        let ocrItem = NSMenuItem(title: "Copy Screen Text (OCR)", action: #selector(copyScreenText), keyEquivalent: "")
        Preferences.shared.ocrShortcut.apply(to: ocrItem)
        menu.addItem(ocrItem)

        menu.addItem(.separator())

        // 3. Screenshot History Submenu
        let historyMenu = NSMenu()
        let openGalleryItem = NSMenuItem(title: "Open Visual History Gallery...", action: #selector(openHistoryGallery), keyEquivalent: "")
        Preferences.shared.historyShortcut.apply(to: openGalleryItem)
        openGalleryItem.image = NSImage(systemSymbolName: "photo.on.rectangle", accessibilityDescription: nil)
        historyMenu.addItem(openGalleryItem)
        historyMenu.addItem(.separator())

        let items = HistoryManager.shared.recentItems
        if items.isEmpty {
            let emptyItem = NSMenuItem(title: "No Screenshots Yet", action: nil, keyEquivalent: "")
            emptyItem.isEnabled = false
            historyMenu.addItem(emptyItem)
        } else {
            for item in items.prefix(8) {
                let sub = NSMenu()
                let editItem = NSMenuItem(title: "Re-open & Edit in ShotKey", action: #selector(reopenHistoryItem(_:)), keyEquivalent: "")
                editItem.representedObject = item
                editItem.target = self
                sub.addItem(editItem)

                let copyItem = NSMenuItem(title: "Copy Image", action: #selector(copyHistoryItemImage(_:)), keyEquivalent: "")
                copyItem.representedObject = item
                copyItem.target = self
                sub.addItem(copyItem)

                let revealItem = NSMenuItem(title: "Reveal in Finder", action: #selector(revealHistoryItem(_:)), keyEquivalent: "")
                revealItem.representedObject = item
                revealItem.target = self
                sub.addItem(revealItem)

                let parentItem = NSMenuItem(title: item.title, action: nil, keyEquivalent: "")
                parentItem.submenu = sub
                historyMenu.addItem(parentItem)
            }
        }
        historyMenu.addItem(.separator())
        let openHistFolder = NSMenuItem(title: "Open History Folder", action: #selector(openHistoryFolder), keyEquivalent: "")
        openHistFolder.target = self
        historyMenu.addItem(openHistFolder)

        let historyParent = NSMenuItem(title: "Screenshot History", action: nil, keyEquivalent: "")
        historyParent.submenu = historyMenu
        historyParent.image = NSImage(systemSymbolName: "clock.arrow.circlepath", accessibilityDescription: nil)
        menu.addItem(historyParent)

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Settings…", action: #selector(showSettings), keyEquivalent: ","))
        menu.addItem(NSMenuItem(title: "Open Screenshots Folder", action: #selector(openFolder), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit ShotKey", action: #selector(quit), keyEquivalent: "q"))

        menu.items.forEach { if $0.target == nil { $0.target = self } }
        statusItem.menu = menu
    }

    // MARK: - Actions
    @objc func openHistoryGallery() {
        HistoryWindowController.shared.show()
    }

    @objc func openHistoryFolder() {
        NSWorkspace.shared.open(HistoryManager.shared.historyBaseURL)
    }

    @objc func reopenHistoryItem(_ sender: NSMenuItem) {
        guard let item = sender.representedObject as? HistoryItem else { return }
        EditorSession.shared.openHistoryItem(item)
    }

    @objc func copyHistoryItemImage(_ sender: NSMenuItem) {
        guard let item = sender.representedObject as? HistoryItem else { return }
        let path = item.editedPath ?? item.originalPath
        if let image = NSImage(contentsOfFile: path),
           let tiff = image.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            let pb = NSPasteboard.general
            pb.clearContents()
            pb.setData(png, forType: .png)
            showToast("✓  Copied to clipboard", screen: NSScreen.main)
        }
    }

    @objc func revealHistoryItem(_ sender: NSMenuItem) {
        guard let item = sender.representedObject as? HistoryItem else { return }
        let path = item.editedPath ?? item.originalPath
        NSWorkspace.shared.selectFile(path, inFileViewerRootedAtPath: "")
    }

    @objc private func captureDisplay() { CaptureService.shared.captureDisplayUnderPointer() }
    @objc private func captureRegion() { SelectionCoordinator.shared.begin() }
    @objc private func editClipboard() { EditorSession.shared.openClipboard() }
    @objc private func openLastEdit() { EditorSession.shared.resumeLastEdit() }
    @objc private func discardLastEdit() { EditorSession.shared.discardLastEdit() }
    @objc private func pickColor() { GlobalUtilitySession.shared.begin(.picker) }
    @objc private func copyScreenText() { GlobalUtilitySession.shared.begin(.ocr) }
    @objc private func showSettings() { settings.show() }
    @objc private func openFolder() { NSWorkspace.shared.open(Preferences.shared.saveFolder) }
    @objc private func quit() { NSApp.terminate(nil) }

    func captureDidSave(_ url: URL, copied: Bool) {
        let point = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(point) }
        let message = copied ? "✓  Saved + copied to clipboard" : "✓  Saved \(url.lastPathComponent)"
        showToast(message, screen: screen)
    }

    func captureDidCopy() {
        let point = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(point) }
        showToast("✓  Copied to clipboard", screen: screen)
    }

    func showColorCopied(_ hex: String, color: NSColor, screen: NSScreen?) {
        showToast("✓  \(hex) copied", screen: screen, color: color)
    }

    func showUtilityMessage(_ message: String, screen: NSScreen?) {
        showToast(message, screen: screen)
    }

    func showToast(_ message: String, screen: NSScreen?, color: NSColor? = nil) {
        let panel = ToastPanel(message: message, screen: screen, color: color)
        toast?.orderOut(nil)
        toast = panel
        panel.orderFrontRegardless()
        if Preferences.shared.notificationSoundEnabled {
            NSSound(named: "Tink")?.play()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { [weak self, weak panel] in
            panel?.orderOut(nil)
            if self?.toast === panel { self?.toast = nil }
        }
    }

    func showError(_ error: Error) { showErrorMessage(error.localizedDescription) }
    func showErrorMessage(_ message: String) {
        DispatchQueue.main.async {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "ShotKey"
            alert.informativeText = message
            if message.contains("permission") {
                alert.addButton(withTitle: "Open Screen Recording Settings")
                alert.addButton(withTitle: "Cancel")
                if alert.runModal() == .alertFirstButtonReturn,
                   let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                    NSWorkspace.shared.open(url)
                }
            } else { alert.runModal() }
        }
    }
}

private let app = NSApplication.shared
private let delegate = AppDelegate()
app.delegate = delegate
app.run()
