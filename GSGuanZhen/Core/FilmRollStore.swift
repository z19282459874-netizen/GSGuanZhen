import Foundation
import SwiftUI
import UIKit

/// 观帧胶卷相册单条成片记录（支持原底片无损重编辑、完整 EXIF 与 AI 构图评分）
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
    var lutName: String
    let compositionScore: Int
    let masterCritique: String
    var aspectRatioRaw: String

    // v7.0 无损重编辑配方参数（全部为可选字段，100% 向后兼容旧版 index.json）
    var lutID: String?
    var lutIntensity: Double?
    var warmthShift: Double?
    var grainAmount: Double?
    var halationAmount: Double?
    var vignetteAmount: Double?
    var renderingProfileRaw: String?
    var aperturePresetRaw: String?
    var watermarkStyleRaw: String?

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

    var resolvedOptics: FilmOpticsSettings {
        FilmOpticsSettings(
            lutIntensity: lutIntensity ?? 0.85,
            grainAmount: grainAmount ?? 0.14,
            halationAmount: halationAmount ?? 0.12,
            vignetteAmount: vignetteAmount ?? 0.10,
            warmthShift: warmthShift ?? 0.0
        )
    }

    var resolvedRenderingProfile: OpticalRenderingProfile {
        OpticalRenderingProfile(rawValue: renderingProfileRaw ?? "") ?? .organicOptical
    }

    var resolvedAperturePreset: AperturePreset? {
        guard let raw = aperturePresetRaw else { return nil }
        return AperturePreset(rawValue: raw)
    }

    var resolvedWatermarkStyle: WatermarkFrameStyle {
        WatermarkFrameStyle(rawValue: watermarkStyleRaw ?? "") ?? .none
    }
}

/// 观帧胶卷本地持久化仓库（Documents/GSFilmRoll，保留最近 60 张精品成片 + 广色域原底片与 EXIF）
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
        rawEXIFData: Data? = nil,
        metadata: CapturedPhotoMetadata,
        shootingMode: ShootingMode,
        lutID: String? = nil,
        optics: FilmOpticsSettings = .subtle,
        renderingProfile: OpticalRenderingProfile = .organicOptical,
        aperturePreset: AperturePreset? = nil,
        watermarkStyle: WatermarkFrameStyle = .none
    ) {
        ioQueue.async { [weak self] in
            guard let self else { return }
            self.ensureDirectory()

            let id = UUID().uuidString
            let imageFile = "\(id).jpg"
            let originalFile: String? = original != nil ? "\(id)_orig.jpg" : nil

            let displayCopy = Self.downscaleIfNeeded(rendered, maxEdge: 2400)
            guard let jpgData = MasterToneProcessor.encodePhotoData(
                image: displayCopy,
                format: .jpeg,
                sourceEXIFData: rawEXIFData,
                quality: 0.90
            ) ?? displayCopy.jpegData(compressionQuality: 0.90) else { return }
            try? jpgData.write(to: self.directoryURL.appendingPathComponent(imageFile), options: .atomic)

            if let orig = original, let origName = originalFile {
                let origCopy = Self.downscaleIfNeeded(orig, maxEdge: 2600)
                if let origData = MasterToneProcessor.encodePhotoData(
                    image: origCopy,
                    format: .jpeg,
                    sourceEXIFData: rawEXIFData,
                    quality: 0.90
                ) ?? origCopy.jpegData(compressionQuality: 0.88) {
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
                aspectRatioRaw: metadata.aspectRatio.rawValue,
                lutID: lutID,
                lutIntensity: optics.lutIntensity,
                warmthShift: optics.warmthShift,
                grainAmount: optics.grainAmount,
                halationAmount: optics.halationAmount,
                vignetteAmount: optics.vignetteAmount,
                renderingProfileRaw: renderingProfile.rawValue,
                aperturePresetRaw: aperturePreset?.rawValue,
                watermarkStyleRaw: watermarkStyle.rawValue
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

    /// 无损重编辑回写：更新胶卷成片图与对应配方参数，保留原底片永不损毁
    func updateNonDestructiveRender(
        for itemID: String,
        rendered: UIImage,
        lutID: String?,
        lutName: String,
        optics: FilmOpticsSettings,
        renderingProfile: OpticalRenderingProfile,
        aperturePreset: AperturePreset?,
        aspectRatio: AspectRatioMode,
        watermarkStyle: WatermarkFrameStyle,
        completion: ((FilmRollItem?) -> Void)? = nil
    ) {
        ioQueue.async { [weak self] in
            guard let self else { return }
            let existing = DispatchQueue.main.sync {
                self.items.first(where: { $0.id == itemID })
            }
            guard var updatedItem = existing else {
                DispatchQueue.main.async { completion?(nil) }
                return
            }

            let sourceEXIF = self.originalData(for: updatedItem)
            let displayCopy = Self.downscaleIfNeeded(rendered, maxEdge: 2400)
            if let jpgData = MasterToneProcessor.encodePhotoData(
                image: displayCopy,
                format: .jpeg,
                sourceEXIFData: sourceEXIF,
                quality: 0.92
            ) ?? displayCopy.jpegData(compressionQuality: 0.90) {
                try? jpgData.write(to: self.directoryURL.appendingPathComponent(updatedItem.imageFileName), options: .atomic)
            }

            updatedItem.lutID = lutID
            updatedItem.lutName = lutName
            updatedItem.lutIntensity = optics.lutIntensity
            updatedItem.warmthShift = optics.warmthShift
            updatedItem.grainAmount = optics.grainAmount
            updatedItem.halationAmount = optics.halationAmount
            updatedItem.vignetteAmount = optics.vignetteAmount
            updatedItem.renderingProfileRaw = renderingProfile.rawValue
            updatedItem.aperturePresetRaw = aperturePreset?.rawValue
            updatedItem.aspectRatioRaw = aspectRatio.rawValue
            updatedItem.watermarkStyleRaw = watermarkStyle.rawValue

            DispatchQueue.main.async {
                if let idx = self.items.firstIndex(where: { $0.id == itemID }) {
                    self.items[idx] = updatedItem
                }
                let snapshot = self.items
                self.ioQueue.async {
                    self.persistIndex(snapshot)
                }
                completion?(updatedItem)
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

    func originalData(for item: FilmRollItem) -> Data? {
        if let orig = item.originalFileName,
           let data = try? Data(contentsOf: directoryURL.appendingPathComponent(orig)) {
            return data
        }
        return try? Data(contentsOf: directoryURL.appendingPathComponent(item.imageFileName))
    }

    private func removeFiles(for item: FilmRollItem) {
        try? FileManager.default.removeItem(at: directoryURL.appendingPathComponent(item.imageFileName))
        if let orig = item.originalFileName {
            try? FileManager.default.removeItem(at: directoryURL.appendingPathComponent(orig))
        }
    }

    private static func downscaleIfNeeded(_ image: UIImage, maxEdge: CGFloat) -> UIImage {
        let normalized = MasterToneProcessor.normalizeOrientation(image)
        let w = normalized.size.width
        let h = normalized.size.height
        let longest = max(w, h)
        guard longest > maxEdge else { return normalized }
        let scale = maxEdge / longest
        let newSize = CGSize(width: (w * scale).rounded(), height: (h * scale).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0
        format.preferredRange = .extended
        return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
            normalized.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
