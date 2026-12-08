import AppKit
import Foundation

final class HistoryWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown && event.keyCode == 53 { // Escape
            close()
            return
        }
        super.sendEvent(event)
    }

    override func cancelOperation(_ sender: Any?) {
        close()
    }
}

final class HistoryCardView: NSView {
    let item: HistoryItem
    var onEdit: ((HistoryItem) -> Void)?
    var onCopy: ((HistoryItem) -> Void)?
    var onCopyOriginal: ((HistoryItem) -> Void)?
    var onReveal: ((HistoryItem) -> Void)?
    var onDelete: ((HistoryItem) -> Void)?

    private let imageView = NSImageView()

    init(item: HistoryItem) {
        self.item = item
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 10
        layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        layer?.borderColor = NSColor.separatorColor.cgColor
        layer?.borderWidth = 1
        buildUI()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func buildUI() {
        let path = item.editedPath ?? item.originalPath
        if let img = NSImage(contentsOfFile: path) {
            imageView.image = img
        } else {
            imageView.image = NSImage(systemSymbolName: "photo", accessibilityDescription: nil)
        }
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.wantsLayer = true
        imageView.layer?.cornerRadius = 7
        imageView.layer?.masksToBounds = true
        imageView.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.2).cgColor
        imageView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = NSTextField(labelWithString: item.title)
        titleLabel.font = .systemFont(ofSize: 13, weight: .bold)
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.maximumNumberOfLines = 1
        titleLabel.setContentCompressionResistancePriority(.required, for: .vertical)

        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, h:mm a"
        let dateStr = formatter.string(from: item.timestamp)
        let subtitleLabel = NSTextField(labelWithString: "\(dateStr) · \(item.width)×\(item.height) px")
        subtitleLabel.font = .systemFont(ofSize: 11)
        subtitleLabel.textColor = .secondaryLabelColor
        subtitleLabel.maximumNumberOfLines = 1
        subtitleLabel.setContentCompressionResistancePriority(.required, for: .vertical)

        let metaRow = NSStackView(views: [subtitleLabel])
        metaRow.orientation = .horizontal
        metaRow.alignment = .centerY
        metaRow.spacing = 6

        if item.isEdited {
            let badge = NSTextField(labelWithString: "EDITED")
            badge.font = .systemFont(ofSize: 9, weight: .bold)
            badge.textColor = .systemBlue
            metaRow.addArrangedSubview(badge)
        }

        let metaStack = NSStackView(views: [titleLabel, metaRow])
        metaStack.orientation = .vertical
        metaStack.alignment = .leading
        metaStack.spacing = 3

        let editBtn = NSButton(title: "Edit", target: self, action: #selector(handleEdit))
        editBtn.bezelStyle = .rounded
        editBtn.controlSize = .small
        editBtn.toolTip = "Open in ShotKey Editor"
        editBtn.setContentHuggingPriority(.defaultHigh, for: .horizontal)

        let copyBtn = NSButton(title: "Copy", target: self, action: #selector(handleCopy))
        copyBtn.bezelStyle = .rounded
        copyBtn.controlSize = .small
        copyBtn.toolTip = item.isEdited ? "Copy edited screenshot" : "Copy screenshot"
        copyBtn.setContentHuggingPriority(.defaultHigh, for: .horizontal)

        var buttons: [NSView] = [editBtn, copyBtn]

        if item.isEdited {
            let copyOrigBtn = NSButton(title: "Copy Original", target: self, action: #selector(handleCopyOriginal))
            copyOrigBtn.bezelStyle = .rounded
            copyOrigBtn.controlSize = .small
            copyOrigBtn.toolTip = "Copy pristine original screenshot without edits"
            copyOrigBtn.setContentHuggingPriority(.defaultHigh, for: .horizontal)
            buttons.append(copyOrigBtn)
        }

        let revealBtn = NSButton(title: "Finder", target: self, action: #selector(handleReveal))
        revealBtn.bezelStyle = .rounded
        revealBtn.controlSize = .small
        revealBtn.toolTip = "Show in Finder"
        revealBtn.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        buttons.append(revealBtn)

        let deleteBtn = NSButton(title: "✕", target: self, action: #selector(handleDelete))
        deleteBtn.bezelStyle = .rounded
        deleteBtn.controlSize = .small
        deleteBtn.toolTip = "Remove from History"
        deleteBtn.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        buttons.append(deleteBtn)

        let buttonStack = NSStackView(views: buttons)
        buttonStack.orientation = .horizontal
        buttonStack.alignment = .centerY
        buttonStack.spacing = 4
        buttonStack.setContentCompressionResistancePriority(.required, for: .vertical)

        let contentStack = NSStackView(views: [imageView, metaStack, buttonStack])
        contentStack.orientation = .vertical
        contentStack.alignment = .leading
        contentStack.spacing = 8
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(contentStack)

        NSLayoutConstraint.activate([
            contentStack.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            contentStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            contentStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            contentStack.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -10),
            imageView.widthAnchor.constraint(equalTo: contentStack.widthAnchor),
            imageView.heightAnchor.constraint(equalToConstant: 125)
        ])
    }

    @objc private func handleEdit() { onEdit?(item) }
    @objc private func handleCopy() { onCopy?(item) }
    @objc private func handleCopyOriginal() { onCopyOriginal?(item) }
    @objc private func handleReveal() { onReveal?(item) }
    @objc private func handleDelete() { onDelete?(item) }

    override func mouseUp(with event: NSEvent) {
        if event.clickCount == 2 {
            onEdit?(item)
        } else {
            super.mouseUp(with: event)
        }
    }
}

private final class FlippedContainerView: NSView {
    override var isFlipped: Bool { true }
}

final class HistoryWindowController: NSWindowController, NSWindowDelegate {
    static let shared = HistoryWindowController()

    private let scrollView = NSScrollView()
    private let containerView = FlippedContainerView()
    private let emptyLabel = NSTextField(wrappingLabelWithString: "No Screenshots Yet\n\nScreenshots you take with ShotKey will appear here with full vector edit history.")

    init() {
        let window = HistoryWindow(
            contentRect: NSRect(x: 0, y: 0, width: 980, height: 650),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "ShotKey: Screenshot History"
        window.center()
        window.minSize = NSSize(width: 660, height: 450)
        window.isReleasedWhenClosed = false
        super.init(window: window)
        window.delegate = self
        setupUI()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setupUI() {
        guard let window = window, let contentView = window.contentView else { return }

        // Header
        let headerLabel = NSTextField(labelWithString: "Screenshot History")
        headerLabel.font = .systemFont(ofSize: 20, weight: .bold)

        let subtitle = NSTextField(labelWithString: "Visual gallery. Re-open any screenshot to edit arrows, text, and boxes.")
        subtitle.font = .systemFont(ofSize: 12)
        subtitle.textColor = .secondaryLabelColor

        let headerText = NSStackView(views: [headerLabel, subtitle])
        headerText.orientation = .vertical
        headerText.alignment = .leading
        headerText.spacing = 2

        let openFolderBtn = NSButton(title: "Open Folder", target: self, action: #selector(openFolder))
        openFolderBtn.bezelStyle = .rounded

        let headerStack = NSStackView(views: [headerText, NSView(), openFolderBtn])
        headerStack.orientation = .horizontal
        headerStack.alignment = .centerY
        headerStack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(headerStack)

        // Scroll view & Grid container
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.documentView = containerView
        contentView.addSubview(scrollView)

        // Empty state label
        emptyLabel.alignment = .center
        emptyLabel.font = .systemFont(ofSize: 14)
        emptyLabel.textColor = .secondaryLabelColor
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(emptyLabel)

        NSLayoutConstraint.activate([
            headerStack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 16),
            headerStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            headerStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),

            scrollView.topAnchor.constraint(equalTo: headerStack.bottomAnchor, constant: 14),
            scrollView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),

            emptyLabel.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor, constant: 20),
            emptyLabel.widthAnchor.constraint(equalToConstant: 340)
        ])
    }

    func show() {
        HistoryManager.shared.loadIndex()
        reloadGrid()
        NSApp.setActivationPolicy(.regular)
        showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    private func reloadGrid() {
        containerView.subviews.forEach { $0.removeFromSuperview() }
        let items = HistoryManager.shared.recentItems

        emptyLabel.isHidden = !items.isEmpty
        scrollView.isHidden = items.isEmpty

        guard !items.isEmpty else { return }

        let cardWidth: CGFloat = 300
        let cardHeight: CGFloat = 255
        let spacing: CGFloat = 16
        let padding: CGFloat = 20

        let scrollWidth = scrollView.contentSize.width > 0 ? scrollView.contentSize.width : (window?.contentView?.bounds.width ?? 980)
        let availableWidth = max(cardWidth * 2 + padding * 2 + spacing, scrollWidth)
        let columns = max(2, Int((availableWidth - padding * 2 + spacing) / (cardWidth + spacing)))
        let rows = (items.count + columns - 1) / columns
        let totalHeight = CGFloat(rows) * (cardHeight + spacing) + padding * 2
        let minHeight = max(totalHeight, scrollView.contentSize.height)

        containerView.frame = NSRect(x: 0, y: 0, width: availableWidth, height: minHeight)

        for (index, item) in items.enumerated() {
            let row = index / columns
            let col = index % columns
            let x = padding + CGFloat(col) * (cardWidth + spacing)
            let y = padding + CGFloat(row) * (cardHeight + spacing)

            let card = HistoryCardView(item: item)
            card.frame = NSRect(x: x, y: y, width: cardWidth, height: cardHeight)

            card.onEdit = { [weak self] it in
                self?.window?.orderOut(nil)
                EditorSession.shared.openHistoryItem(it)
            }
            card.onCopy = { [weak self] it in
                let path = it.editedPath ?? it.originalPath
                if let image = NSImage(contentsOfFile: path),
                   let tiff = image.tiffRepresentation,
                   let rep = NSBitmapImageRep(data: tiff),
                   let png = rep.representation(using: .png, properties: [:]) {
                    let pb = NSPasteboard.general
                    pb.clearContents()
                    pb.setData(png, forType: .png)
                    let msg = it.isEdited ? "✓ Copied edited image" : "✓ Copied to clipboard"
                    AppDelegate.shared?.showUtilityMessage(msg, screen: self?.window?.screen)
                }
            }
            card.onCopyOriginal = { [weak self] it in
                let path = it.originalPath
                if let image = NSImage(contentsOfFile: path),
                   let tiff = image.tiffRepresentation,
                   let rep = NSBitmapImageRep(data: tiff),
                   let png = rep.representation(using: .png, properties: [:]) {
                    let pb = NSPasteboard.general
                    pb.clearContents()
                    pb.setData(png, forType: .png)
                    AppDelegate.shared?.showUtilityMessage("✓ Copied original image", screen: self?.window?.screen)
                }
            }
            card.onReveal = { it in
                let path = it.editedPath ?? it.originalPath
                NSWorkspace.shared.selectFile(path, inFileViewerRootedAtPath: "")
            }
            card.onDelete = { [weak self] it in
                self?.deleteItem(it)
            }

            containerView.addSubview(card)
        }
    }

    private func deleteItem(_ item: HistoryItem) {
        HistoryManager.shared.deleteItem(id: item.id)
        reloadGrid()
    }

    @objc private func openFolder() {
        NSWorkspace.shared.open(HistoryManager.shared.historyBaseURL)
    }

    func windowDidResize(_ notification: Notification) {
        reloadGrid()
    }

    func windowWillClose(_ notification: Notification) {
        if !EditorSession.shared.isActive {
            NSApp.setActivationPolicy(.accessory)
        }
    }
}
