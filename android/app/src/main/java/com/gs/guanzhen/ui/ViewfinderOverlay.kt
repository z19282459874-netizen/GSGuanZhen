package com.gs.guanzhen.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.gs.guanzhen.core.AspectRatioMode
import com.gs.guanzhen.core.CompositionFeedback
import com.gs.guanzhen.core.GSTheme
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin

/**
 * GS Frame v8.2 冰芯单 Pass GPU Canvas 取景引导层：
 * - 零静态构图线（纯净无黄金分割线/九宫格）
 * - 0.1° 水平仪 / 俯拍双十字 + 四角主体追踪框 + 目标锚点圆环与动态箭头
 * - 横竖屏自适应 1:1 Letterbox / Pillarbox 光学遮幅
 */
@Composable
fun ViewfinderOverlay(
    feedback: CompositionFeedback,
    aspectRatioMode: AspectRatioMode,
    isAIEnabled: Boolean,
    focusPoint: Offset?,
    modifier: Modifier = Modifier
) {
    BoxWithConstraints(modifier = modifier.fillMaxSize()) {
        val density = LocalDensity.current
        val widthPx = with(density) { maxWidth.toPx() }
        val heightPx = with(density) { maxHeight.toPx() }
        val isLandscape = widthPx > heightPx

        Canvas(modifier = Modifier.fillMaxSize()) {
            val w = size.width
            val h = size.height
            val cx = w * 0.5f
            val cy = h * 0.5f
            val activeAccent = if (feedback.isOptimal) GSTheme.LakeMist else GSTheme.LakePrimary

            if (isAIEnabled) {
                // 1. 0.1° 水平仪 / 俯拍双十字
                val hz = feedback.horizon
                val hColor = if (hz.isLevel) GSTheme.LakeMist else GSTheme.LakePrimary
                if (hz.isTopDown) {
                    val arm = 16.dp.toPx()
                    drawLine(Color.White.copy(alpha = 0.45f), Offset(cx, cy - arm), Offset(cx, cy + arm), strokeWidth = 1.5.dp.toPx())
                    drawLine(Color.White.copy(alpha = 0.45f), Offset(cx - arm, cy), Offset(cx + arm, cy), strokeWidth = 1.5.dp.toPx())
                    val ox = cx + hz.topDownOffsetX * 32.dp.toPx()
                    val oy = cy + hz.topDownOffsetY * 32.dp.toPx()
                    drawLine(hColor, Offset(ox, oy - arm), Offset(ox, oy + arm), strokeWidth = 2.2.dp.toPx(), cap = StrokeCap.Round)
                    drawLine(hColor, Offset(ox - arm, oy), Offset(ox + arm, oy), strokeWidth = 2.2.dp.toPx(), cap = StrokeCap.Round)
                } else if (abs(hz.rollDegrees) < 28f) {
                    val tickInner = 38.dp.toPx()
                    val tickOuter = 52.dp.toPx()
                    drawLine(Color.White.copy(alpha = 0.45f), Offset(cx - tickOuter, cy), Offset(cx - tickInner, cy), strokeWidth = 1.5.dp.toPx())
                    drawLine(Color.White.copy(alpha = 0.45f), Offset(cx + tickInner, cy), Offset(cx + tickOuter, cy), strokeWidth = 1.5.dp.toPx())

                    val rad = (-hz.rollDegrees * PI / 180.0).toFloat()
                    val half = if (hz.isLevel) 44.dp.toPx() else 32.dp.toPx()
                    val dx = cos(rad) * half
                    val dy = sin(rad) * half
                    drawLine(
                        color = hColor.copy(alpha = 0.94f),
                        start = Offset(cx - dx, cy - dy),
                        end = Offset(cx + dx, cy + dy),
                        strokeWidth = (if (hz.isLevel) 2.2f else 1.7f).dp.toPx(),
                        cap = StrokeCap.Round
                    )
                }

                // 2. 四角主体追踪框
                feedback.subjectBox?.let { box ->
                    val minX = box.left * w
                    val minY = box.top * h
                    val bw = (box.width() * w).coerceAtLeast(40.dp.toPx())
                    val bh = (box.height() * h).coerceAtLeast(40.dp.toPx())
                    val maxX = minX + bw
                    val maxY = minY + bh
                    val corner = min(22.dp.toPx(), min(bw, bh) * 0.24f)
                    val path = Path().apply {
                        moveTo(minX, minY + corner); lineTo(minX, minY); lineTo(minX + corner, minY)
                        moveTo(maxX - corner, minY); lineTo(maxX, minY); lineTo(maxX, minY + corner)
                        moveTo(maxX, maxY - corner); lineTo(maxX, maxY); lineTo(maxX - corner, maxY)
                        moveTo(minX + corner, maxY); lineTo(minX, maxY); lineTo(minX, maxY - corner)
                    }
                    val alpha = if (feedback.isTargetLocked) 0.96f else 0.68f
                    drawPath(
                        path = path,
                        color = activeAccent.copy(alpha = alpha),
                        style = Stroke(width = (if (feedback.isTargetLocked) 2.0f else 1.5f).dp.toPx(), cap = StrokeCap.Round)
                    )
                }

                // 3. 目标构图圆环 + 主体锚点 + 动态指引箭头
                val sx = feedback.subjectAnchorX
                val sy = feedback.subjectAnchorY
                val tx = feedback.targetAnchorX
                val ty = feedback.targetAnchorY
                if (sx != null && sy != null && tx != null && ty != null) {
                    val start = Offset(sx * w, sy * h)
                    val end = Offset(tx * w, ty * h)
                    val dist = hypot((end.x - start.x).toDouble(), (end.y - start.y).toDouble()).toFloat()
                    val aligned = feedback.isOptimal || dist < 18.dp.toPx()
                    val op = if (feedback.isTargetLocked) 0.95f else 0.72f

                    val ringR = (if (aligned) 12f else 15f).dp.toPx()
                    drawCircle(activeAccent.copy(alpha = if (aligned) 0.22f else 0.08f), ringR, end)
                    drawCircle(activeAccent.copy(alpha = op), ringR, end, style = Stroke(width = (if (aligned) 1.9f else 1.3f).dp.toPx()))
                    drawCircle(Color.White.copy(alpha = 0.95f), 2.2.dp.toPx(), end)

                    val dotR = (if (aligned) 4.2f else 3.2f).dp.toPx()
                    drawCircle((if (aligned) GSTheme.LakeMist else activeAccent).copy(alpha = op), dotR, start)
                    drawCircle(Color.White.copy(alpha = 0.85f), dotR, start, style = Stroke(width = 1.dp.toPx()))

                    if (!aligned && dist > 28.dp.toPx()) {
                        val ux = (end.x - start.x) / dist
                        val uy = (end.y - start.y) / dist
                        val tStart = Offset(start.x + ux * 10.dp.toPx(), start.y + uy * 10.dp.toPx())
                        val tEnd = Offset(end.x - ux * 18.dp.toPx(), end.y - uy * 18.dp.toPx())
                        val angle = atan2(uy.toDouble(), ux.toDouble())
                        val head = 11.dp.toPx()
                        val headAng = PI / 6.0
                        val arrowPath = Path().apply {
                            moveTo(tStart.x, tStart.y)
                            lineTo(tEnd.x, tEnd.y)
                            moveTo(
                                (tEnd.x - head * cos(angle - headAng)).toFloat(),
                                (tEnd.y - head * sin(angle - headAng)).toFloat()
                            )
                            lineTo(tEnd.x, tEnd.y)
                            lineTo(
                                (tEnd.x - head * cos(angle + headAng)).toFloat(),
                                (tEnd.y - head * sin(angle + headAng)).toFloat()
                            )
                        }
                        drawPath(
                            path = arrowPath,
                            color = activeAccent.copy(alpha = if (feedback.isTargetLocked) 0.88f else 0.60f),
                            style = Stroke(
                                width = (if (feedback.isTargetLocked) 1.8f else 1.4f).dp.toPx(),
                                cap = StrokeCap.Round,
                                pathEffect = if (feedback.isTargetLocked) null else PathEffect.dashPathEffect(floatArrayOf(12f, 10f))
                            )
                        )
                    }
                }
            }

            // 4. 点击对焦四角框
            focusPoint?.let { fp ->
                val r = 30.dp.toPx()
                val path = Path().apply {
                    val c = 12.dp.toPx()
                    val minX = fp.x - r; val maxX = fp.x + r
                    val minY = fp.y - r; val maxY = fp.y + r
                    moveTo(minX, minY + c); lineTo(minX, minY); lineTo(minX + c, minY)
                    moveTo(maxX - c, minY); lineTo(maxX, minY); lineTo(maxX, minY + c)
                    moveTo(maxX, maxY - c); lineTo(maxX, maxY); lineTo(maxX - c, maxY)
                    moveTo(minX + c, maxY); lineTo(minX, maxY); lineTo(minX, maxY - c)
                }
                drawPath(path, GSTheme.LakeMist, style = Stroke(width = 1.8.dp.toPx(), cap = StrokeCap.Round))
                drawCircle(GSTheme.LakeMist, 2.5.dp.toPx(), fp)
            }

            // 5. 横竖屏自适应 1:1 电影画幅遮幅（同时支持上下 Letterbox 与左右 Pillarbox）
            val targetRatio = aspectRatioMode.targetRatio(isLandscape)
            if (targetRatio != null && h > 1f) {
                val screenAspect = w / h
                val maskColor = GSTheme.ObsidianCanvas.copy(alpha = 0.84f)
                val borderColor = GSTheme.LakeMist.copy(alpha = 0.36f)
                if (screenAspect > targetRatio + 0.008f) {
                    val frameW = (h * targetRatio).coerceAtMost(w)
                    val side = ((w - frameW) * 0.5f).coerceAtLeast(0f)
                    drawRect(maskColor, Offset.Zero, Size(side, h))
                    drawRect(maskColor, Offset(w - side, 0f), Size(side, h))
                    drawLine(borderColor, Offset(side, 0f), Offset(side, h), strokeWidth = 1.dp.toPx())
                    drawLine(borderColor, Offset(w - side, 0f), Offset(w - side, h), strokeWidth = 1.dp.toPx())
                } else if (screenAspect < targetRatio - 0.008f) {
                    val frameH = (w / targetRatio).coerceAtMost(h)
                    val bar = ((h - frameH) * 0.5f).coerceAtLeast(0f)
                    drawRect(maskColor, Offset.Zero, Size(w, bar))
                    drawRect(maskColor, Offset(0f, h - bar), Size(w, bar))
                    drawLine(borderColor, Offset(0f, bar), Offset(w, bar), strokeWidth = 1.dp.toPx())
                    drawLine(borderColor, Offset(0f, h - bar), Offset(w, h - bar), strokeWidth = 1.dp.toPx())
                }
            }
        }

        // 轻量主体徽标（零高斯模糊开销）
        if (isAIEnabled && feedback.subjectBox != null && !feedback.subjectLabel.isNullOrBlank()) {
            val box = feedback.subjectBox
            val xPx = (box.left * widthPx).roundToInt().coerceIn(24, (widthPx - 140).roundToInt().coerceAtLeast(24))
            val yPx = (box.top * heightPx - 54).roundToInt().coerceAtLeast(24)
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier
                    .offset { IntOffset(xPx, yPx) }
                    .background(
                        if (feedback.isTargetLocked) GSTheme.LakePrimary else Color.Black.copy(alpha = 0.58f),
                        RoundedCornerShape(50)
                    )
                    .border(0.6.dp, Color.White.copy(alpha = 0.25f), RoundedCornerShape(50))
                    .padding(horizontal = 8.dp, vertical = 2.dp)
            ) {
                Box(
                    modifier = Modifier
                        .size(5.dp)
                        .background(if (feedback.isTargetLocked) GSTheme.DeepInk else GSTheme.LakeMist, CircleShape)
                )
                Spacer(Modifier.width(4.dp))
                Text(
                    text = feedback.subjectLabel,
                    color = if (feedback.isTargetLocked) GSTheme.DeepInk else Color.White.copy(alpha = 0.92f),
                    fontSize = 10.sp,
                    fontWeight = if (feedback.isTargetLocked) FontWeight.Bold else FontWeight.Medium
                )
            }
        }

        // 画幅角标
        if (aspectRatioMode != AspectRatioMode.FULL) {
            Box(
                modifier = Modifier
                    .align(Alignment.BottomEnd)
                    .padding(end = if (isLandscape) 114.dp else 14.dp, bottom = if (isLandscape) 14.dp else 210.dp)
                    .background(Color.Black.copy(alpha = 0.55f), RoundedCornerShape(50))
                    .border(0.6.dp, Color.White.copy(alpha = 0.2f), RoundedCornerShape(50))
                    .padding(horizontal = 8.dp, vertical = 3.dp)
            ) {
                Text(
                    text = aspectRatioMode.badgeSubtitle,
                    color = GSTheme.LakeMist,
                    fontSize = 9.sp,
                    fontFamily = FontFamily.Monospace,
                    fontWeight = FontWeight.SemiBold
                )
            }
        }
    }
}
