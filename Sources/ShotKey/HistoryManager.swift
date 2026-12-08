import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct HistoryItem: Codable, Identifiable {
    var id: UUID
    var timestamp: Date
    var title: String
    var originalPath: String
    var editedPath: String?
    var projectPath: String?
    var width: Int
    var height: Int
    var isEdited: Bool
}

struct HistoryProjectData: Codable {
    var version: Int
    var width: CGFloat
    var height: CGFloat
    var state: EditorState
}

final class HistoryManager: @unchecked Sendable {
    static let shared = HistoryManager()

    private let fileManager = FileManager.default
    private let queue = DispatchQueue(label: "com.abubakar.shotkey.historyQueue", qos: .utility)

    var historyBaseURL: URL {
        let home = fileManager.homeDirectoryForCurrentUser
        let url = home.appendingPathComponent(".shotkey/history", isDirectory: true)
        if !fileManager.fileExists(atPath: url.path) {
            try? fileManager.createDirectory(at: url, withIntermediateDirectories: true)
        }
        return url
    }

    private var indexURL: URL {
        historyBaseURL.appendingPathComponent("index.json")
    }

    private(set) var recentItems: [HistoryItem] = []

    init() {
        loadIndex()
    }

    func loadIndex() {
        queue.sync {
            guard fileManager.fileExists(atPath: indexURL.path),
                  let data = try? Data(contentsOf: indexURL),
                  let items = try? JSONDecoder().decode([HistoryItem].self, from: data) else {
                recentItems = []
                return
            }
            recentItems = items
        }
    }

    private func saveIndex() {
        if let data = try? JSONEncoder().encode(recentItems) {
            try? data.write(to: indexURL)
        }
    }

    func deleteItem(id: UUID) {
        queue.sync {
            recentItems.removeAll { $0.id == id }
            saveIndex()
            let itemDir = historyBaseURL.appendingPathComponent(id.uuidString, isDirectory: true)
            try? fileManager.removeItem(at: itemDir)
        }
        DispatchQueue.main.async {
            AppDelegate.shared?.refreshMenu()
        }
    }

    func recordCapture(
        originalImage: CGImage,
        editedImage: CGImage?,
        editorState: EditorState?,
        exportedURL: URL? = nil
    ) {
        queue.async { [weak self] in
            guard let self = self else { return }
            let id = UUID()
            let itemDir = self.historyBaseURL.appendingPathComponent(id.uuidString, isDirectory: true)
            try? self.fileManager.createDirectory(at: itemDir, withIntermediateDirectories: true)

            let originalURL = itemDir.appendingPathComponent("original.png")
            self.writePNG(originalImage, to: originalURL)

            var editedURLString: String? = nil
            if let edited = editedImage {
                let editedURL = itemDir.appendingPathComponent("edited.png")
                self.writePNG(edited, to: editedURL)
                editedURLString = editedURL.path
            } else if let exported = exportedURL {
                editedURLString = exported.path
            }

            var projectURLString: String? = nil
            if let state = editorState, !state.annotations.isEmpty || state.crop != nil {
                let project = HistoryProjectData(
                    version: 1,
                    width: CGFloat(originalImage.width),
                    height: CGFloat(originalImage.height),
                    state: state
                )
                let projURL = itemDir.appendingPathComponent("project.json")
                if let data = try? JSONEncoder().encode(project) {
                    try? data.write(to: projURL)
                    projectURLString = projURL.path
                }
            }

            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
            let title = "Screenshot \(formatter.string(from: Date()))"

            let item = HistoryItem(
                id: id,
                timestamp: Date(),
                title: title,
                originalPath: originalURL.path,
                editedPath: editedURLString,
                projectPath: projectURLString,
                width: originalImage.width,
                height: originalImage.height,
                isEdited: projectURLString != nil || editedURLString != nil
            )

            self.recentItems.insert(item, at: 0)
            if self.recentItems.count > 50 {
                self.recentItems = Array(self.recentItems.prefix(50))
            }
            self.saveIndex()

            DispatchQueue.main.async {
                AppDelegate.shared?.refreshMenu()
            }
        }
    }

    func loadProjectData(for item: HistoryItem) -> (CGImage, EditorState?)? {
        guard fileManager.fileExists(atPath: item.originalPath),
              let originalImage = loadCGImage(from: URL(fileURLWithPath: item.originalPath)) else {
            return nil
        }

        var state: EditorState? = nil
        if let projPath = item.projectPath,
           fileManager.fileExists(atPath: projPath),
           let data = try? Data(contentsOf: URL(fileURLWithPath: projPath)),
           let proj = try? JSONDecoder().decode(HistoryProjectData.self, from: data) {
            state = proj.state
        }
        return (originalImage, state)
    }

    private func writePNG(_ image: CGImage, to url: URL) {
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(dest, image, nil)
        CGImageDestinationFinalize(dest)
    }

    private func loadCGImage(from url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              CGImageSourceGetCount(source) > 0 else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}
