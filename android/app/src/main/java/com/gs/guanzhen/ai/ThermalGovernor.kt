package com.gs.guanzhen.ai

import android.content.Context
import android.os.Build
import android.os.PowerManager
import com.gs.guanzhen.core.AIModelTrack
import com.gs.guanzhen.core.PerformanceMode
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow

data class ThermalPolicy(
    val detectorTrack: AIModelTrack = AIModelTrack.PRO,
    val detectorIntervalMs: Long = 520L,
    val sceneIntervalMs: Long = 2400L,
    val isIdleCruising: Boolean = false,
    val isThrottled: Boolean = false,
    val throttleBadge: String? = null,
    val thermalTitle: String = "清凉正常"
)

/**
 * GS Frame Android 冰芯 2.0 温控与算力调度中枢
 * 实时监听 Android PowerManager 热状态、省电模式与陀螺仪静止巡航，确保实时取景冰凉持久 60fps
 */
class ThermalGovernor(context: Context) {
    private val powerManager = context.getSystemService(Context.POWER_SERVICE) as PowerManager
    private val _policy = MutableStateFlow(ThermalPolicy())
    val policy: StateFlow<ThermalPolicy> = _policy

    @Volatile
    var userMode: PerformanceMode = PerformanceMode.BALANCED
        private set

    private var lastActiveMs = System.currentTimeMillis()
    private var isIdle = false

    fun setUserMode(mode: PerformanceMode) {
        userMode = mode
        refresh(isMoving = true)
    }

    fun wakeUp() {
        lastActiveMs = System.currentTimeMillis()
        if (isIdle) {
            isIdle = false
            refresh(isMoving = true)
        }
    }

    fun updateMotion(angularSpeed: Float) {
        val now = System.currentTimeMillis()
        if (angularSpeed > 0.06f) {
            lastActiveMs = now
            if (isIdle) {
                isIdle = false
                refresh(isMoving = true)
            }
        } else if (!isIdle && now - lastActiveMs > 1900L && userMode != PerformanceMode.EXTREME) {
            isIdle = true
            refresh(isMoving = false)
        } else if (now % 1500L < 60L) {
            refresh(isMoving = false)
        }
    }

    fun refresh(isMoving: Boolean = false) {
        val thermalStatus = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            powerManager.currentThermalStatus
        } else {
            PowerManager.THERMAL_STATUS_NONE
        }
        val lowPower = powerManager.isPowerSaveMode

        var track = when (userMode) {
            PerformanceMode.EXTREME -> AIModelTrack.ULTRA
            PerformanceMode.BALANCED -> AIModelTrack.PRO
            PerformanceMode.COOL -> AIModelTrack.LITE
        }
        var detInterval = when (userMode) {
            PerformanceMode.EXTREME -> 420L
            PerformanceMode.BALANCED -> 550L
            PerformanceMode.COOL -> 950L
        }
        var sceneInterval = when (userMode) {
            PerformanceMode.EXTREME -> 1800L
            PerformanceMode.BALANCED -> 2400L
            PerformanceMode.COOL -> 3600L
        }
        var throttled = false
        var badge: String? = null
        var title = "清凉正常"

        if (lowPower) {
            track = AIModelTrack.LITE
            detInterval = maxOf(detInterval, 900L)
            sceneInterval = maxOf(sceneInterval, 3400L)
            throttled = true
            badge = "省电护航 · 轻轨"
        }

        when {
            thermalStatus >= PowerManager.THERMAL_STATUS_SEVERE -> {
                track = AIModelTrack.LITE
                detInterval = 1300L
                sceneInterval = 4800L
                throttled = true
                badge = "智能降温 · 轻载"
                title = "较热 · 智能降频中"
            }
            thermalStatus >= PowerManager.THERMAL_STATUS_MODERATE -> {
                track = AIModelTrack.LITE
                detInterval = maxOf(detInterval, 850L)
                sceneInterval = maxOf(sceneInterval, 3600L)
                throttled = true
                badge = "冰芯护航 · 轻轨"
                title = "轻度温热 · 已护航"
            }
            thermalStatus == PowerManager.THERMAL_STATUS_LIGHT -> {
                if (track == AIModelTrack.ULTRA) track = AIModelTrack.PRO
                title = "微温 · 稳定运行"
            }
        }

        if (isIdle && !isMoving) {
            detInterval = maxOf(detInterval, 2200L)
            sceneInterval = maxOf(sceneInterval, 5000L)
        }

        val next = ThermalPolicy(
            detectorTrack = track,
            detectorIntervalMs = detInterval,
            sceneIntervalMs = sceneInterval,
            isIdleCruising = isIdle,
            isThrottled = throttled,
            throttleBadge = badge,
            thermalTitle = title
        )
        if (next != _policy.value) {
            _policy.value = next
        }
    }
}
