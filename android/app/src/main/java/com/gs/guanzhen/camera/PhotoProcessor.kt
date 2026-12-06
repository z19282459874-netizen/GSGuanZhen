package com.gs.guanzhen.camera

import android.content.ContentValues
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import com.gs.guanzhen.ai.OnnxVisionEngine
import com.gs.guanzhen.core.AperturePreset
import com.gs.guanzhen.core.AspectRatioMode
import com.gs.guanzhen.core.CapturedPhotoItem
import com.gs.guanzhen.core.FilmLUTCatalog
import com.gs.guanzhen.core.FilmOpticsSettings
import com.gs.guanzhen.core.ShootingMode
import com.gs.guanzhen.core.WatermarkStyle
import java.io.File
import java.io.FileOutputStream
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.UUID
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * GS Frame Android 旗舰成片后处理管线：
 * 1. 按需 DepthAnythingV2 真光学渐变大光圈虚化
 * 2. 65³ 3D LUT 三线性全分辨率调色 + 色温 + 高光晕影 + 光学暗角
 * 3. 横竖屏自适应 6 大画幅 1:1 裁切
 * 4. 4 款高定胶片水印相框
 * 5. MediaStore 系统相册保存 + 本地无损胶卷归档
 */
class PhotoProcessor(
    private val context: Context,
    private val visionEngine: OnnxVisionEngine
) {
    private val lutCache = LinkedHashMap<String, ByteArray>(4, 0.75f, true)

    fun processAndSave(
        sourceBitmap: Bitmap,
        shootingMode: ShootingMode,
        aperturePreset: AperturePreset,
        lutId: String?,
        optics: FilmOpticsSettings,
        aspectRatioMode: AspectRatioMode,
        watermarkStyle: WatermarkStyle,
        templateName: String,
        score: Int,
        critique: String,
        exifSummary: String,
        useUltraDepth: Boolean = false
    ): CapturedPhotoItem {
        // 1. 画幅 1:1 精准裁切（横竖屏自动匹配）
        var working = cropToAspect(sourceBitmap, aspectRatioMode)

        // 2. 大光圈模式：按需调用 DepthAnythingV2 ONNX 真深度渐变虚化
        if (shootingMode == ShootingMode.APERTURE) {
            val depth = visionEngine.estimateDepthMapOnDemand(working, useBaseUltra = useUltraDepth)
            if (depth != null) {
                val depthSize = if (useUltraDepth && depth.size == 518 * 518) 518 else 392
                val bokeh = applyDepthBokeh(working, depth, depthSize, aperturePreset)
                if (working !== sourceBitmap) working.recycle()
                working = bokeh
            }
        }

        // 3. 65³ 3D LUT + 胶片光学调色
        val effectiveLut = if (!lutId.isNullOrBlank() && lutId != FilmLUTCatalog.NATURAL_ID) lutId else null
        if (effectiveLut != null) {
            val graded = applyLut65AndOptics(working, effectiveLut, optics)
            if (working !== sourceBitmap) working.recycle()
            working = graded
        }

        // 4. 高定水印相框
        if (watermarkStyle != WatermarkStyle.NONE) {
            val framed = applyWatermark(working, watermarkStyle, templateName, exifSummary)
            if (working !== sourceBitmap) working.recycle()
            working = framed
        }

        // 5. 写入本地胶卷目录 & 系统 MediaStore 相册
        val id = UUID.randomUUID().toString()
        val rollDir = File(context.filesDir, "film_roll").apply { mkdirs() }
        val localFile = File(rollDir, "GS_${System.currentTimeMillis()}.jpg")
        FileOutputStream(localFile).use { out ->
            working.compress(Bitmap.CompressFormat.JPEG, 95, out)
        }

        val galleryUri = saveToMediaStore(working)
        if (working !== sourceBitmap) working.recycle()

        return CapturedPhotoItem(
            id = id,
            uriString = galleryUri ?: localFile.toURI().toString(),
            filePath = localFile.absolutePath,
            templateName = templateName,
            lutName = FilmLUTCatalog.byId(effectiveLut).name,
            score = score,
            critique = critique,
            exifSummary = exifSummary,
            timestamp = System.currentTimeMillis()
        )
    }

    fun applyLut65AndOptics(src: Bitmap, lutId: String, optics: FilmOpticsSettings): Bitmap {
        val lutBytes = loadLut65(lutId) ?: return src.copy(Bitmap.Config.ARGB_8888, false)
        val w = src.width
        val h = src.height
        val pixels = IntArray(w * h)
        src.getPixels(pixels, 0, w, 0, 0, w, h)

        val intensity = optics.lutIntensity.coerceIn(0f, 1f)
        val warmth = optics.warmthShift * 0.13f
        val halation = optics.halationAmount.coerceIn(0f, 1f)
        val vigAmt = optics.vignetteAmount.coerceIn(0f, 1f)
        val invW = 1f / max(1, w)
        val invH = 1f / max(1, h)

        for (y in 0 until h) {
            val ny = (y * invH - 0.5f) * 1.15f
            val rowOff = y * w
            for (x in 0 until w) {
                val p = pixels[rowOff + x]
                val sr = ((p shr 16) and 0xFF) / 255f
                val sg = ((p shr 8) and 0xFF) / 255f
                val sb = (p and 0xFF) / 255f

                // 65³ 3D LUT trilinear lookup
                val rf = sr * 64f
                val gf = sg * 64f
                val bf = sb * 64f
                val r0 = rf.toInt().coerceIn(0, 63)
                val g0 = gf.toInt().coerceIn(0, 63)
                val b0 = bf.toInt().coerceIn(0, 63)
                val r1 = r0 + 1
                val g1 = g0 + 1
                val b1 = b0 + 1
                val dr = rf - r0
                val dg = gf - g0
                val db = bf - b0

                fun sample(ri: Int, gi: Int, bi: Int, ch: Int): Float {
                    val idx = ((bi * 65 + gi) * 65 + ri) * 4 + ch
                    return (lutBytes[idx].toInt() and 0xFF) / 255f
                }

                fun trilinear(ch: Int): Float {
                    val c000 = sample(r0, g0, b0, ch)
                    val c100 = sample(r1, g0, b0, ch)
                    val c010 = sample(r0, g1, b0, ch)
                    val c110 = sample(r1, g1, b0, ch)
                    val c001 = sample(r0, g0, b1, ch)
                    val c101 = sample(r1, g0, b1, ch)
                    val c011 = sample(r0, g1, b1, ch)
                    val c111 = sample(r1, g1, b1, ch)
                    val c00 = c000 + (c100 - c000) * dr
                    val c10 = c010 + (c110 - c010) * dr
                    val c01 = c001 + (c101 - c001) * dr
                    val c11 = c011 + (c111 - c011) * dr
                    val c0 = c00 + (c10 - c00) * dg
                    val c1 = c01 + (c11 - c01) * dg
                    return c0 + (c1 - c0) * db
                }

                var r = sr + (trilinear(0) - sr) * intensity
                var g = sg + (trilinear(1) - sg) * intensity
                var b = sb + (trilinear(2) - sb) * intensity

                if (abs(warmth) > 0.003f) {
                    r *= (1f + warmth)
                    g *= (1f + warmth * 0.24f)
                    b *= (1f - warmth * 1.18f)
                }

                if (halation > 0.03f) {
                    val lum = 0.299f * r + 0.587f * g + 0.114f * b
                    if (lum > 0.76f) {
                        val t = ((lum - 0.76f) / 0.24f).coerceIn(0f, 1f)
                        val hi = t * t * (3f - 2f * t) * min(0.28f, halation * 0.26f)
                        r += hi
                        g += hi * 0.34f
                        b += hi * 0.10f
                    }
                }

                if (vigAmt > 0.02f) {
                    val nx = x * invW - 0.5f
                    val distSq = nx * nx + ny * ny
                    val t = ((distSq - 0.18f) / 0.74f).coerceIn(0f, 1f)
                    val vig = 1f - (t * t * (3f - 2f * t)) * min(0.75f, vigAmt * 0.65f)
                    r *= vig; g *= vig; b *= vig
                }

                val ri = (r.coerceIn(0f, 1f) * 255f).roundToInt()
                val gi = (g.coerceIn(0f, 1f) * 255f).roundToInt()
                val bi = (b.coerceIn(0f, 1f) * 255f).roundToInt()
                pixels[rowOff + x] = Color.rgb(ri, gi, bi)
            }
        }
        val out = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        out.setPixels(pixels, 0, w, 0, 0, w, h)
        return out
    }

    fun cropToAspect(src: Bitmap, mode: AspectRatioMode): Bitmap {
        val isLandscape = src.width > src.height
        val target = mode.targetRatio(isLandscape) ?: return src
        val current = src.width.toFloat() / max(1, src.height)
        val x: Int
        val y: Int
        val cw: Int
        val ch: Int
        if (current > target + 0.005f) {
            ch = src.height
            cw = (ch * target).roundToInt().coerceIn(16, src.width)
            x = (src.width - cw) / 2
            y = 0
        } else if (current < target - 0.005f) {
            cw = src.width
            ch = (cw / target).roundToInt().coerceIn(16, src.height)
            x = 0
            y = (src.height - ch) / 2
        } else {
            return src
        }
        return Bitmap.createBitmap(src, x, y, cw, ch)
    }

    private fun applyDepthBokeh(
        src: Bitmap,
        depthMap: FloatArray,
        depthSize: Int,
        preset: AperturePreset
    ): Bitmap {
        val w = src.width
        val h = src.height
        // 生成柔美散景底层（高效下采样再双线性上采样，极速且光斑丝滑）
        val downScale = (preset.blurRadius / 3.5f).coerceIn(2.5f, 9f)
        val bw = (w / downScale).roundToInt().coerceAtLeast(32)
        val bh = (h / downScale).roundToInt().coerceAtLeast(32)
        val small = Bitmap.createScaledBitmap(src, bw, bh, true)
        val blurred = Bitmap.createScaledBitmap(small, w, h, true)
        small.recycle()

        val sharpPixels = IntArray(w * h)
        val blurPixels = IntArray(w * h)
        src.getPixels(sharpPixels, 0, w, 0, 0, w, h)
        blurred.getPixels(blurPixels, 0, w, 0, 0, w, h)
        blurred.recycle()

        // 中心焦平面深度均值
        var focusDepth = 0f
        var count = 0
        for (dy in (depthSize * 0.42).toInt()..(depthSize * 0.58).toInt()) {
            for (dx in (depthSize * 0.42).toInt()..(depthSize * 0.58).toInt()) {
                focusDepth += depthMap[dy * depthSize + dx]
                count++
            }
        }
        focusDepth /= max(1, count)

        val outPixels = IntArray(w * h)
        val sensitivity = (2.8f + preset.blurRadius * 0.08f)
        for (y in 0 until h) {
            val dy = (y * depthSize / h).coerceIn(0, depthSize - 1)
            val row = y * w
            for (x in 0 until w) {
                val dx = (x * depthSize / w).coerceIn(0, depthSize - 1)
                val d = depthMap[dy * depthSize + dx]
                val coc = ((abs(d - focusDepth) - 0.08f) * sensitivity).coerceIn(0f, 1f)
                val sp = sharpPixels[row + x]
                val bp = blurPixels[row + x]
                if (coc <= 0.01f) {
                    outPixels[row + x] = sp
                } else {
                    val r = (((sp shr 16) and 0xFF) * (1f - coc) + ((bp shr 16) and 0xFF) * coc).roundToInt()
                    val g = (((sp shr 8) and 0xFF) * (1f - coc) + ((bp shr 8) and 0xFF) * coc).roundToInt()
                    val b = ((sp and 0xFF) * (1f - coc) + (bp and 0xFF) * coc).roundToInt()
                    outPixels[row + x] = Color.rgb(r, g, b)
                }
            }
        }
        val out = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        out.setPixels(outPixels, 0, w, 0, 0, w, h)
        return out
    }

    private fun applyWatermark(
        src: Bitmap,
        style: WatermarkStyle,
        templateName: String,
        exifSummary: String
    ): Bitmap {
        val w = src.width
        val h = src.height
        val barH = max(90, (min(w, h) * 0.11f).roundToInt())
        val isDark = style == WatermarkStyle.GALLERY_DARK
        val pad = if (style == WatermarkStyle.POLAROID) max(28, (min(w, h) * 0.035f).roundToInt()) else 0

        if (style == WatermarkStyle.MINIMAL_CORNER) {
            val out = src.copy(Bitmap.Config.ARGB_8888, true)
            val canvas = Canvas(out)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(220, 255, 255, 255)
                textSize = max(26f, min(w, h) * 0.024f)
                typeface = Typeface.create(Typeface.SANS_SERIF, Typeface.BOLD)
                setShadowLayer(6f, 0f, 2f, Color.argb(160, 0, 0, 0))
            }
            canvas.drawText("GS FRAME · $exifSummary", w * 0.04f, h - h * 0.04f, paint)
            return out
        }

        val outW = w + pad * 2
        val outH = h + pad + barH
        val out = Bitmap.createBitmap(outW, outH, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(out)
        canvas.drawColor(if (isDark) Color.rgb(10, 14, 21) else Color.WHITE)
        canvas.drawBitmap(src, pad.toFloat(), pad.toFloat(), null)

        val titlePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = if (isDark) Color.WHITE else Color.rgb(18, 22, 28)
            textSize = barH * 0.28f
            typeface = Typeface.create(Typeface.SANS_SERIF, Typeface.BOLD)
        }
        val subPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = if (isDark) Color.rgb(124, 196, 250) else Color.rgb(90, 102, 118)
            textSize = barH * 0.20f
            typeface = Typeface.MONOSPACE
        }
        val baseY = pad + h + barH * 0.56f
        canvas.drawText("GS FRAME · $templateName", pad + outW * 0.045f, baseY, titlePaint)
        val exifW = subPaint.measureText(exifSummary)
        canvas.drawText(exifSummary, outW - pad - outW * 0.045f - exifW, baseY, subPaint)
        return out
    }

    private fun loadLut65(lutId: String): ByteArray? {
        synchronized(lutCache) {
            lutCache[lutId]?.let { return it }
        }
        return try {
            val data = context.assets.open("luts/$lutId.gslut65").use { it.readBytes() }
            synchronized(lutCache) {
                if (lutCache.size >= 3) {
                    val firstKey = lutCache.keys.firstOrNull()
                    if (firstKey != null) lutCache.remove(firstKey)
                }
                lutCache[lutId] = data
            }
            data
        } catch (_: Exception) {
            null
        }
    }

    private fun saveToMediaStore(bitmap: Bitmap): String? {
        return try {
            val name = "GSFrame_${SimpleDateFormat("yyyyMMdd_HHmmss", Locale.US).format(Date())}.jpg"
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, name)
                put(MediaStore.MediaColumns.MIME_TYPE, "image/jpeg")
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    put(MediaStore.MediaColumns.RELATIVE_PATH, "${Environment.DIRECTORY_DCIM}/GSFrame")
                    put(MediaStore.MediaColumns.IS_PENDING, 1)
                }
            }
            val uri = context.contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                ?: return null
            context.contentResolver.openOutputStream(uri)?.use { out ->
                bitmap.compress(Bitmap.CompressFormat.JPEG, 95, out)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                values.clear()
                values.put(MediaStore.MediaColumns.IS_PENDING, 0)
                context.contentResolver.update(uri, values, null, null)
            }
            uri.toString()
        } catch (_: Exception) {
            null
        }
    }
}
