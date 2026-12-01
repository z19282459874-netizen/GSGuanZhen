import CoreGraphics
import CoreVideo
import Foundation
import ImageIO
import Vision

/// 智能无感「人像姿态导演」引擎：
/// 仅在画面检测到人像时激活，基于 Apple Vision 人体骨骼关键点提供男友视角机位、头顶留白与防关节裁切建议
final class PortraitPoseDirector {
    func analyzePose(
        pixelBuffer: CVPixelBuffer,
        orientation: CGImagePropertyOrientation,
        humanRect: CGRect?,
        gazeDirection: GazeDirection
    ) -> PortraitPoseGuidance {
        guard humanRect != nil else { return .inactive }

        let request = VNDetectHumanBodyPoseRequest()
        let handler = VNImageRequestHandler(
            cvPixelBuffer: pixelBuffer,
            orientation: orientation,
            options: [:]
        )

        do {
            try handler.perform([request])
        } catch {
            return .inactive
        }

        guard let obs = request.results?.first,
              let points = try? obs.recognizedPoints(.all) else {
            return .inactive
        }

        func uiPoint(_ key: VNHumanBodyPoseObservation.JointName, minConf: Float = 0.30) -> CGPoint? {
            guard let pt = points[key], pt.confidence >= minConf else { return nil }
            return CGPoint(x: pt.location.x, y: 1.0 - pt.location.y)
        }

        let nose = uiPoint(.nose)
        let neck = uiPoint(.neck)
        let leftShoulder = uiPoint(.leftShoulder)
        let rightShoulder = uiPoint(.rightShoulder)
        let root = uiPoint(.root)
        let leftKnee = uiPoint(.leftKnee)
        let rightKnee = uiPoint(.rightKnee)
        let leftAnkle = uiPoint(.leftAnkle)
        let rightAnkle = uiPoint(.rightAnkle)

        let headPt = nose ?? neck
        let shoulderCenter: CGPoint?
        if let ls = leftShoulder, let rs = rightShoulder {
            shoulderCenter = CGPoint(x: (ls.x + rs.x) * 0.5, y: (ls.y + rs.y) * 0.5)
        } else {
            shoulderCenter = neck
        }

        // 估算头顶 Y（鼻尖上方约半个肩宽/头高）
        let estimatedHeadTopY: CGFloat
        if let h = headPt {
            let headOffset: CGFloat = (shoulderCenter != nil) ? max(0.05, abs((shoulderCenter!.y) - h.y) * 0.95) : 0.08
            estimatedHeadTopY = max(0, h.y - headOffset)
        } else if let hr = humanRect {
            estimatedHeadTopY = hr.minY
        } else {
            return .inactive
        }

        // 检测是否误在膝盖或脚踝关节边缘“切腿”
        var jointCropWarning = false
        if let lk = leftKnee, lk.y > 0.91 && leftAnkle == nil {
            jointCropWarning = true
        }
        if let rk = rightKnee, rk.y > 0.91 && rightAnkle == nil {
            jointCropWarning = true
        }

        let loc = LocalizationManager.shared
        var cue: String? = nil

        if estimatedHeadTopY < 0.06 {
            cue = loc.t("人像导演：头顶太贴边，镜头略微上扬留出呼吸空间", en: "Pose: Too tight above head, tilt slightly up", ja: "人物：頭上が窮屈です、少し上へ")
        } else if estimatedHeadTopY > 0.34 {
            cue = loc.t("人像导演：头顶留白过多，机位微降拍出修长比例", en: "Pose: Too much headroom, lower angle for taller look", ja: "人物：頭上が空きすぎ、少しローアングルに")
        } else if jointCropWarning {
            cue = loc.t("人像导演：避免在膝盖关节处裁切，略退半步或放低机位", en: "Pose: Avoid cropping at knees, step back slightly", ja: "人物：膝の関節でのカットを避けて少し引いて")
        } else if let la = leftAnkle ?? rightAnkle, la.y < 0.84 {
            cue = loc.t("人像导演：全身人像脚底贴近底边，机位微降更显腿长", en: "Pose: Place feet near bottom edge for long-leg ratio", ja: "人物：足元を下端近くへ、脚長バランスに")
        } else if gazeDirection == .left, let h = headPt, h.x < 0.44 {
            cue = loc.t("人像导演：人物朝左看，右移至右侧留出视线空间", en: "Pose: Looking left — place subject right for lead room", ja: "人物：左向き視線、人物を右寄りに配置")
        } else if gazeDirection == .right, let h = headPt, h.x > 0.56 {
            cue = loc.t("人像导演：人物朝右看，左移至左侧留出视线空间", en: "Pose: Looking right — place subject left for lead room", ja: "人物：右向き視線、人物を左寄りに配置")
        } else if let ls = leftShoulder, let rs = rightShoulder {
            let shoulderSpan = abs(ls.x - rs.x)
            if shoulderSpan > 0.42 {
                cue = loc.t("人像导演：可让人物微侧身 30°，线条更立体修长", en: "Pose: Have subject angle shoulders 30° for depth", ja: "人物：肩を30°斜めにすると立体的になります")
            } else {
                cue = loc.t("人像导演：头顶留白与身形比例极佳，随时定格", en: "Pose: Ideal headroom & body proportion", ja: "人物：頭上余白とバランスが最適です")
            }
        }

        return PortraitPoseGuidance(
            isActive: true,
            cueText: cue,
            headPoint: headPt,
            shoulderCenter: shoulderCenter,
            hipCenter: root,
            headroomRatio: estimatedHeadTopY,
            hasJointCropWarning: jointCropWarning
        )
    }
}
