import Foundation
import SwiftUI
import UIKit

/// 观帧胶卷相册单条成片记录（支持原图/成片按住对比、完整 EXIF 与 AI 构图评分）
struct FilmRollItem: Identifiable, Codable, Equatable {
    let id: String
    let createdAt: Date
    let imageFileName: String
    let originalFileName: String?
    let shootingMode: String
    let deviceName: String
    let focalLengthMM: Int
    let aperture: String
    let shutterSpeed: String
    let iso: Int
    let masterName: String
    let lutName: String
    let compositionScore: Int
    let masterCritique: String
    let aspectRatioRaw: String

    var toCapturedMetadata: CapturedPhotoMetadata {
        CapturedPhotoMetadata(
            deviceName: deviceName,
            focalLengthMM: focalLengthMM,
            aperture: aperture,
            shutterSpeed: shutterSpeed,
            iso: iso,
            masterName: masterName,
            lutName: lutName,
            compositionScore: compositionScore,
            masterCritique: masterCritique,
            aspectRatio: AspectRatioMode(rawValue: aspectRatioRaw) ?? .full,
            timestamp: createdAt
        )
    }
}

/// 观帧胶卷本地持久化仓库（Documents/GSFilmRoll，最多保留最近 60 张精品成片）
final class FilmRollStore: ObservableObject {
    static let shared = FilmRollStore()

    @Published private(set) var items: [FilmRollItem] = []

    private let ioQueue = DispatchQueue(label: "com.gs.guanzhen.filmroll", qos: .utility)
    private let maxItems = 60

    private var directoryURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("GSFilmRoll", isDirectory: true)
    }

    private var indexURL: URL {
        directoryURL.appendingPathComponent("index.json")
    }

    private init() {
        ioQueue.async { [weak self] in
            self?.loadIndex()
        }
    }

    private func ensureDirectory() {
        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
    }

    private func loadIndex() {
        ensureDirectory()
        guard let data = try? Data(contentsOf: indexURL),
              let decoded = try? JSONDecoder().decode([FilmRollItem].self, from: data) else {
            return
        }
        DispatchQueue.main.async {
            self.items = decoded
        }
    }

    private func persistIndex(_ list: [FilmRollItem]) {
        ensureDirectory()
        if let data = try? JSONEncoder().encode(list) {
            try? data.write(to: indexURL, options: .atomic)
        }
    }

    func saveCapture(
        rendered: UIImage,
        original: UIImage?,
        metadata: CapturedPhotoMetadata,
        shootingMode: ShootingMode
    ) {
        ioQueue.async { [weak self] in
            guard let self else { return }
            self.ensureDirectory()

            let id = UUID().uuidString
            let imageFile = "\(id).jpg"
            let originalFile: String? = original != nil ? "\(id)_orig.jpg" : nil

            let displayCopy = Self.downscaleIfNeeded(rendered, maxEdge: 2048)
            guard let jpgData = displayCopy.jpegData(compressionQuality: 0.88) else { return }
            try? jpgData.write(to: self.directoryURL.appendingPathComponent(imageFile), options: .atomic)

            if let orig = original, let origName = originalFile {
                let origCopy = Self.downscaleIfNeeded(orig, maxEdge: 1600)
                if let origData = origCopy.jpegData(compressionQuality: 0.80) {
                    try? origData.write(to: self.directoryURL.appendingPathComponent(origName), options: .atomic)
                }
            }

            let entry = FilmRollItem(
                id: id,
                createdAt: metadata.timestamp,
                imageFileName: imageFile,
                originalFileName: originalFile,
                shootingMode: shootingMode.localizedTitle,
                deviceName: metadata.deviceName,
                focalLengthMM: metadata.focalLengthMM,
                aperture: metadata.aperture,
                shutterSpeed: metadata.shutterSpeed,
                iso: metadata.iso,
                masterName: metadata.masterName,
                lutName: metadata.lutName,
                compositionScore: metadata.compositionScore,
                masterCritique: metadata.masterCritique,
                aspectRatioRaw: metadata.aspectRatio.rawValue
            )

            DispatchQueue.main.async {
                var updated = [entry] + self.items
                if updated.count > self.maxItems {
                    let evicted = updated.suffix(from: self.maxItems)
                    for old in evicted {
                        self.removeFiles(for: old)
                    }
                    updated = Array(updated.prefix(self.maxItems))
                }
                self.items = updated
                self.ioQueue.async {
                    self.persistIndex(updated)
                }
            }
        }
    }

    func delete(_ item: FilmRollItem) {
        DispatchQueue.main.async {
            self.items.removeAll { $0.id == item.id }
            let snapshot = self.items
            self.ioQueue.async {
                self.removeFiles(for: item)
                self.persistIndex(snapshot)
            }
        }
    }

    func image(for item: FilmRollItem) -> UIImage? {
        let url = directoryURL.appendingPathComponent(item.imageFileName)
        return UIImage(contentsOfFile: url.path)
    }

    func originalImage(for item: FilmRollItem) -> UIImage? {
        guard let orig = item.originalFileName else { return nil }
        let url = directoryURL.appendingPathComponent(orig)
        return UIImage(contentsOfFile: url.path)
    }

    private func removeFiles(for item: FilmRollItem) {
        try? FileManager.default.removeItem(at: directoryURL.appendingPathComponent(item.imageFileName))
        if let orig = item.originalFileName {
            try? FileManager.default.removeItem(at: directoryURL.appendingPathComponent(orig))
        }
    }

    private static func downscaleIfNeeded(_ image: UIImage, maxEdge: CGFloat) -> UIImage {
        let w = image.size.width
        let h = image.size.height
        let longest = max(w, h)
        guard longest > maxEdge else { return image }
        let scale = maxEdge / longest
        let newSize = CGSize(width: w * scale, height: h * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0
        return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
