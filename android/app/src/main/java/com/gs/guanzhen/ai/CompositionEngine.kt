package com.gs.guanzhen.ai

import android.graphics.RectF
import com.gs.guanzhen.core.AspectRatioMode
import com.gs.guanzhen.core.CompositionFeedback
import com.gs.guanzhen.core.DetectedSubject
import com.gs.guanzhen.core.HorizonStatus
import com.gs.guanzhen.core.ShootingTemplate
import com.gs.guanzhen.core.TemplateLibrary
import kotlin.math.abs
import kotlin.math.hypot
import kotlin.math.roundToInt

/**
 * GS Frame Android 构图导演引擎：
 * 全横竖屏画幅坐标系自适应 + 迟滞防抖 + 手动双击锁点 + 100 分制构图打分
 */
class CompositionEngine {
    private var smoothedScore = 72f
    private var stableAutoTemplate: ShootingTemplate = TemplateLibrary.defaultTemplate
    private var pendingTemplateId: String? = null
    private var pendingStartMs: Long = 0L
    private var wasOptimal = false

    private var lockedPointX: Float? = null
    private var lockedPointY: Float? = null
    private var lockedLabel: String? = null

    fun lockTargetAt(normX: Float, normY: Float, label: String?) {
        lockedPointX = normX.coerceIn(0.05f, 0.95f)
        lockedPointY = normY.coerceIn(0.05f, 0.95f)
        lockedLabel = label ?: "已锁主体"
    }

    fun unlockTarget() {
        lockedPointX = null
        lockedPointY = null
        lockedLabel = null
    }

    fun activeFrameRect(mode: AspectRatioMode, viewW: Float, viewH: Float): RectF {
        if (viewW <= 10f || viewH <= 10f) return RectF(0f, 0f, 1f, 1f)
        val isLandscape = viewW > viewH
        val ratio = mode.targetRatio(isLandscape) ?: return RectF(0f, 0f, 1f, 1f)
        val screenAspect = viewW / viewH
        return when {
            screenAspect > ratio + 0.008f -> {
                val frameW = (viewH * ratio).coerceAtMost(viewW)
                val side = ((viewW - frameW) * 0.5f) / viewW
                RectF(side, 0f, 1f - side, 1f)
            }
            screenAspect < ratio - 0.008f -> {
                val frameH = (viewW / ratio).coerceAtMost(viewH)
                val bar = ((viewH - frameH) * 0.5f) / viewH
                RectF(0f, bar, 1f, 1f - bar)
            }
            else -> RectF(0f, 0f, 1f, 1f)
        }
    }

    fun evaluate(
        analysis: OnnxVisionEngine.FrameAnalysisResult,
        horizon: HorizonStatus,
        manualTemplate: ShootingTemplate?,
        aspectRatioMode: AspectRatioMode,
        viewW: Float,
        viewH: Float
    ): CompositionFeedback {
        val now = System.currentTimeMillis()
        val frame = activeFrameRect(aspectRatioMode, viewW, viewH)

        // 1. 模板匹配（手动优先；自动模式 850ms 迟滞防横跳）
        val template: ShootingTemplate
        val isAuto: Boolean
        if (manualTemplate != null) {
            template = manualTemplate
            isAuto = false
        } else {
            val candidate = TemplateLibrary.matchBestTemplate(
                tags = analysis.sceneTags,
                hasPerson = analysis.hasPerson,
                hasAnimal = analysis.hasAnimal,
                isTopDown = horizon.isTopDown
            )
            if (candidate.id == stableAutoTemplate.id) {
                pendingTemplateId = null
            } else if (pendingTemplateId != candidate.id) {
                pendingTemplateId = candidate.id
                pendingStartMs = now
            } else if (now - pendingStartMs >= 850L) {
                stableAutoTemplate = candidate
                pendingTemplateId = null
            }
            template = stableAutoTemplate
            isAuto = true
        }

        // 2. 选择主追踪目标（支持双击手锁）
        val primary: DetectedSubject? = if (lockedPointX != null && lockedPointY != null) {
            val lx = lockedPointX!!
            val ly = lockedPointY!!
            analysis.subjects.minByOrNull { hypot((it.anchorX - lx).toDouble(), (it.anchorY - ly).toDouble()) }
                ?.takeIf { hypot((it.anchorX - lx).toDouble(), (it.anchorY - ly).toDouble()) < 0.25 }
                ?.also {
                    lockedPointX = it.anchorX
                    lockedPointY = it.anchorY
                }
        } else {
            analysis.subjects
                .filterNot { it.isBackgroundFurniture }
                .maxByOrNull { salience(it) }
        }

        val targetX = frame.left + template.targetAnchorX * frame.width()
        val targetY = frame.top + template.targetAnchorY * frame.height()

        if (primary == null) {
            val levelScore = if (horizon.isTopDown) {
                val err = hypot(horizon.topDownOffsetX.toDouble(), horizon.topDownOffsetY.toDouble()).toFloat()
                (100f * (1f - (err / 0.38f).coerceIn(0f, 1f)))
            } else {
                (100f * (1f - (abs(horizon.rollDegrees) / 14f).coerceIn(0f, 1f)))
            }
            smoothedScore = smoothedScore * 0.88f + levelScore * 0.12f
            val finalScore = smoothedScore.roundToInt().coerceIn(50, 99)
            val isOpt = finalScore >= 86 && horizon.isLevel
            wasOptimal = isOpt
            val hint = when {
                horizon.isTopDown && !horizon.isLevel -> "微调机身，对齐中央俯拍双十字"
                !horizon.isLevel -> if (horizon.rollDegrees > 0) "机身顺时针微调水平" else "机身逆时针微调水平"
                else -> template.shootingTip
            }
            return CompositionFeedback(
                activeTemplate = template,
                isAutoMatched = isAuto,
                score = finalScore,
                isOptimal = isOpt,
                primaryHint = hint,
                sceneTags = analysis.displayTags,
                horizon = horizon
            )
        }

        val normDX = (targetX - primary.anchorX) / frame.width().coerceAtLeast(0.15f)
        val normDY = (targetY - primary.anchorY) / frame.height().coerceAtLeast(0.15f)
        val dist = hypot(normDX.toDouble(), normDY.toDouble()).toFloat()

        val alignScore = 62f * (1f - (dist / 0.34f).coerceIn(0f, 1f))
        val levelScore = 24f * (1f - (abs(horizon.rollDegrees) / 14f).coerceIn(0f, 1f))
        val rawScore = (alignScore + levelScore + 14f).coerceIn(35f, 100f)
        smoothedScore = smoothedScore * 0.86f + rawScore * 0.14f
        val finalScore = smoothedScore.roundToInt()

        val isAligned = dist < 0.068f
        val isOpt = (finalScore >= 84 && isAligned && horizon.isLevel) ||
            (wasOptimal && finalScore >= 76 && dist < 0.095f && abs(horizon.rollDegrees) <= 3.0f)
        wasOptimal = isOpt

        val hint = buildDirectionalHint(normDX, normDY, dist, horizon, isOpt)

        return CompositionFeedback(
            activeTemplate = template,
            isAutoMatched = isAuto,
            score = finalScore,
            isOptimal = isOpt,
            primaryHint = hint,
            sceneTags = analysis.displayTags,
            subjectBox = primary.box,
            subjectLabel = if (lockedPointX != null) lockedLabel else primary.zhLabel,
            subjectAnchorX = primary.anchorX,
            subjectAnchorY = primary.anchorY,
            targetAnchorX = targetX,
            targetAnchorY = targetY,
            isTargetLocked = lockedPointX != null,
            horizon = horizon
        )
    }

    private fun buildDirectionalHint(
        dx: Float,
        dy: Float,
        dist: Float,
        horizon: HorizonStatus,
        isOptimal: Boolean
    ): String {
        if (isOptimal) return "完美构图 · 立刻按下快门"
        if (!horizon.isLevel && abs(horizon.rollDegrees) > 3.5f) {
            return if (horizon.rollDegrees > 0) "水平略倾 · 顺时针微调机身" else "水平略倾 · 逆时针微调机身"
        }
        if (dist < 0.07f) return "构图已落位 · 轻按快门"
        val horiz = when {
            dx > 0.055f -> "左移"
            dx < -0.055f -> "右移"
            else -> ""
        }
        val vert = when {
            dy > 0.055f -> "上抬"
            dy < -0.055f -> "下压"
            else -> ""
        }
        return when {
            horiz.isNotEmpty() && vert.isNotEmpty() -> "镜头${horiz}并${vert}，对准目标圆环"
            horiz.isNotEmpty() -> "镜头略向${horiz}，对准目标圆环"
            vert.isNotEmpty() -> "镜头略微${vert}，对准目标圆环"
            else -> "微调构图，对齐目标圆环"
        }
    }

    private fun salience(obj: DetectedSubject): Float {
        val dist = hypot((obj.anchorX - 0.5f).toDouble(), (obj.anchorY - 0.5f).toDouble()).toFloat()
        val centerW = (1f - dist * 1.1f).coerceAtLeast(0.25f)
        val priority = when {
            obj.isPerson -> 1.5f
            obj.isAnimal -> 1.4f
            else -> 1.0f
        }
        return obj.confidence * centerW * priority
    }
}
