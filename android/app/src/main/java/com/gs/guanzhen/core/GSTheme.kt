package com.gs.guanzhen.core

import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color

/**
 * GS 观帧 / GS Frame v8.2 统一视觉设计系统（Android 原生镜像）
 * 克制冰川浅蓝 (#7CC4FA / #BAE6FD，8%–12% 视觉面积) × 中性冷银烟熏液态玻璃
 */
object GSTheme {
    val LakePrimary = Color(0xFF7CC4FA)
    val LakeMist = Color(0xFFBAE6FD)
    val LakeDeep = Color(0xFF3B82C4)
    val DeepInk = Color(0xFF09131F)

    val ObsidianCanvas = Color(0xFF070A0F)
    val SmokedGlassBase = Color(0xFF0C1017)
    val SilverHighlight = Color(0xFFE2ECF8)
    val AlertCoral = Color(0xFFFF6B6B)
    val WarmAmber = Color(0xFFFFB86C)

    val LakeGradient = Brush.linearGradient(listOf(LakeMist, LakePrimary))
    val SilverTitaniumGradient = Brush.linearGradient(
        listOf(Color(0xFFF4F8FC), Color(0xFFB4C4D8))
    )
    val SheetBackdrop = Brush.verticalGradient(
        listOf(Color(0xFF0D1420), ObsidianCanvas)
    )
}
