package com.gs.guanzhen.ai

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.view.Surface
import com.gs.guanzhen.core.HorizonStatus
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.hypot
import kotlin.math.sqrt

/**
 * 60Hz 陀螺仪 + 重力传感器引擎：实时解算 0.1° 全向水平仪、90° 俯拍双十字靶心、角速度与防抖读数
 */
class MotionSensorManager(context: Context) : SensorEventListener {
    private val sensorManager = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private val gravitySensor = sensorManager.getDefaultSensor(Sensor.TYPE_GRAVITY)
        ?: sensorManager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
    private val gyroSensor = sensorManager.getDefaultSensor(Sensor.TYPE_GYROSCOPE)

    @Volatile
    var displayRotation: Int = Surface.ROTATION_0

    @Volatile
    var latestHorizon: HorizonStatus = HorizonStatus()
        private set

    @Volatile
    var latestAngularSpeed: Float = 0f
        private set

    private var smoothGx = 0f
    private var smoothGy = 9.8f
    private var smoothGz = 0f

    fun start() {
        gravitySensor?.let {
            sensorManager.registerListener(this, it, SensorManager.SENSOR_DELAY_GAME)
        }
        gyroSensor?.let {
            sensorManager.registerListener(this, it, SensorManager.SENSOR_DELAY_GAME)
        }
    }

    fun stop() {
        sensorManager.unregisterListener(this)
    }

    override fun onSensorChanged(event: SensorEvent) {
        when (event.sensor.type) {
            Sensor.TYPE_GRAVITY, Sensor.TYPE_ACCELEROMETER -> {
                val alpha = 0.22f
                smoothGx = smoothGx * (1f - alpha) + event.values[0] * alpha
                smoothGy = smoothGy * (1f - alpha) + event.values[1] * alpha
                smoothGz = smoothGz * (1f - alpha) + event.values[2] * alpha

                val mag = sqrt(smoothGx * smoothGx + smoothGy * smoothGy + smoothGz * smoothGz)
                    .coerceAtLeast(0.01f)
                val nx = smoothGx / mag
                val ny = smoothGy / mag
                val nz = smoothGz / mag

                // 俯拍判定：镜头近乎垂直向下（|nz| > 0.88）
                if (abs(nz) > 0.88f) {
                    val ox = when (displayRotation) {
                        Surface.ROTATION_90 -> -ny
                        Surface.ROTATION_270 -> ny
                        else -> nx
                    }.coerceIn(-0.45f, 0.45f)
                    val oy = when (displayRotation) {
                        Surface.ROTATION_90 -> nx
                        Surface.ROTATION_270 -> -nx
                        else -> ny
                    }.coerceIn(-0.45f, 0.45f)
                    val level = hypot(ox.toDouble(), oy.toDouble()) < 0.06
                    latestHorizon = HorizonStatus(
                        rollDegrees = 0f,
                        isLevel = level,
                        isTopDown = true,
                        topDownOffsetX = ox,
                        topDownOffsetY = oy
                    )
                    return
                }

                // 将重力投影到当前屏幕坐标系，确保竖屏 / 左横屏 / 右横屏水平仪均以屏幕底边为 0° 基准
                val screenDownX: Float
                val screenDownY: Float
                when (displayRotation) {
                    Surface.ROTATION_90 -> {
                        screenDownX = -ny
                        screenDownY = nx
                    }
                    Surface.ROTATION_270 -> {
                        screenDownX = ny
                        screenDownY = -nx
                    }
                    Surface.ROTATION_180 -> {
                        screenDownX = -nx
                        screenDownY = -ny
                    }
                    else -> {
                        screenDownX = nx
                        screenDownY = ny
                    }
                }

                val rollRad = atan2(screenDownX.toDouble(), screenDownY.toDouble())
                var rollDeg = Math.toDegrees(rollRad).toFloat()
                if (rollDeg > 90f) rollDeg -= 180f
                if (rollDeg < -90f) rollDeg += 180f

                latestHorizon = HorizonStatus(
                    rollDegrees = rollDeg,
                    isLevel = abs(rollDeg) <= 1.5f,
                    isTopDown = false
                )
            }

            Sensor.TYPE_GYROSCOPE -> {
                val speed = sqrt(
                    event.values[0] * event.values[0] +
                        event.values[1] * event.values[1] +
                        event.values[2] * event.values[2]
                )
                latestAngularSpeed = latestAngularSpeed * 0.65f + speed * 0.35f
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit
}
