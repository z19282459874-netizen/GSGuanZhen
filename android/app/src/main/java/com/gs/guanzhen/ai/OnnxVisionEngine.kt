package com.gs.guanzhen.ai

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.RectF
import android.util.Log
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.face.FaceDetection
import com.google.mlkit.vision.face.FaceDetectorOptions
import com.google.mlkit.vision.face.FaceLandmark
import com.google.mlkit.vision.label.ImageLabeling
import com.google.mlkit.vision.label.defaults.ImageLabelerOptions
import com.gs.guanzhen.core.AIModelTrack
import com.gs.guanzhen.core.DetectedSubject
import java.io.File
import java.io.FileOutputStream
import java.nio.FloatBuffer
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlin.math.max
import kotlin.math.min

/**
 * GS Frame Android 满血离线 AI 推理引擎（冰芯 2.0 架构）：
 * - 实时取景轨：ONNX Runtime Mobile 三轨 YOLO11n / YOLO11m / YOLO11x（正向旋转帧 + 误检过滤）
 *   + ML Kit 离线精准人眼关键点 + 400 类场景语义（带室内/桌面互斥门控，彻底杜绝白纸变霞光/笔变剪刀）
 * - 拍照/暗房按需轨：DepthAnythingV2 (Base/Small) 真光学景深虚化 + Real-ESRGAN x2plus 2× 暗房超分（用完即卸载）
 */
class OnnxVisionEngine(private val context: Context) {
    private val env: OrtEnvironment = OrtEnvironment.getEnvironment()
    private val modelLock = Any()

    private var activeYoloSession: OrtSession? = null
    private var activeYoloTrack: AIModelTrack? = null
    private val sceneVoteWindow = ArrayDeque<Set<String>>()
    private var lastConsensusTags: Set<String> = emptySet()
    private var lastConsensusDisplay: List<String> = emptyList()

    private val faceDetector = FaceDetection.getClient(
        FaceDetectorOptions.Builder()
            .setPerformanceMode(FaceDetectorOptions.PERFORMANCE_MODE_FAST)
            .setLandmarkMode(FaceDetectorOptions.LANDMARK_MODE_ALL)
            .build()
    )
    private val imageLabeler = ImageLabeling.getClient(
        ImageLabelerOptions.Builder()
            .setConfidenceThreshold(0.55f)
            .build()
    )

    data class FrameAnalysisResult(
        val subjects: List<DetectedSubject>,
        val sceneTags: Set<String>,
        val displayTags: List<String>,
        val hasPerson: Boolean,
        val hasAnimal: Boolean
    )

    private fun extractAssetToCache(assetPath: String): File? {
        return try {
            val outDir = File(context.filesDir, "gs_models")
            if (!outDir.exists()) outDir.mkdirs()
            val fileName = assetPath.substringAfterLast('/')
            val outFile = File(outDir, fileName)
            if (outFile.exists() && outFile.length() > 1024L) {
                return outFile
            }
            context.assets.open(assetPath).use { input ->
                FileOutputStream(outFile).use { output ->
                    input.copyTo(output, 65536)
                }
            }
            outFile
        } catch (e: Exception) {
            Log.w(TAG, "Model asset unavailable: $assetPath (${e.message})")
            null
        }
    }

    private fun getOrLoadYolo(preferred: AIModelTrack): OrtSession? {
        synchronized(modelLock) {
            if (activeYoloSession != null && activeYoloTrack == preferred) {
                return activeYoloSession
            }
            val assetOrder = when (preferred) {
                AIModelTrack.ULTRA -> listOf("models/yolo11x.onnx", "models/yolo11m.onnx", "models/yolo11n.onnx")
                AIModelTrack.PRO -> listOf("models/yolo11m.onnx", "models/yolo11n.onnx")
                AIModelTrack.LITE -> listOf("models/yolo11n.onnx", "models/yolo11m.onnx")
            }
            for (path in assetOrder) {
                val file = extractAssetToCache(path) ?: continue
                try {
                    activeYoloSession?.close()
                    val opts = OrtSession.SessionOptions().apply {
                        setIntraOpNumThreads(4)
                        setOptimizationLevel(OrtSession.SessionOptions.OptLevel.ALL_OPT)
                    }
                    activeYoloSession = env.createSession(file.absolutePath, opts)
                    activeYoloTrack = preferred
                    Log.i(TAG, "Loaded Android ONNX YOLO: $path")
                    return activeYoloSession
                } catch (e: Exception) {
                    Log.w(TAG, "Failed to load $path: ${e.message}")
                }
            }
            return activeYoloSession
        }
    }

    /**
     * 对已旋转至屏幕正向的帧执行融合检测（YOLO + ML Kit 人眼 + 可选低频场景标签）
     */
    fun analyzeUprightFrame(
        uprightBitmap: Bitmap,
        track: AIModelTrack,
        runSceneLabels: Boolean
    ): FrameAnalysisResult {
        val subjects = mutableListOf<DetectedSubject>()
        val mlImage = InputImage.fromBitmap(uprightBitmap, 0)

        // 1. ML Kit 精准人脸与双眸关键点
        var hasFace = false
        val faceLatch = CountDownLatch(1)
        faceDetector.process(mlImage)
            .addOnSuccessListener { faces ->
                val w = uprightBitmap.width.toFloat().coerceAtLeast(1f)
                val h = uprightBitmap.height.toFloat().coerceAtLeast(1f)
                for (face in faces) {
                    val b = face.boundingBox
                    val rect = RectF(
                        (b.left / w).coerceIn(0f, 1f),
                        (b.top / h).coerceIn(0f, 1f),
                        (b.right / w).coerceIn(0f, 1f),
                        (b.bottom / h).coerceIn(0f, 1f)
                    )
                    if (rect.width() < 0.04f || rect.height() < 0.04f) continue
                    val leftEye = face.getLandmark(FaceLandmark.LEFT_EYE)?.position
                    val rightEye = face.getLandmark(FaceLandmark.RIGHT_EYE)?.position
                    val eyeX = when {
                        leftEye != null && rightEye != null -> ((leftEye.x + rightEye.x) * 0.5f / w).coerceIn(0f, 1f)
                        leftEye != null -> (leftEye.x / w).coerceIn(0f, 1f)
                        rightEye != null -> (rightEye.x / w).coerceIn(0f, 1f)
                        else -> rect.centerX()
                    }
                    val eyeY = when {
                        leftEye != null && rightEye != null -> ((leftEye.y + rightEye.y) * 0.5f / h).coerceIn(0f, 1f)
                        leftEye != null -> (leftEye.y / h).coerceIn(0f, 1f)
                        rightEye != null -> (rightEye.y / h).coerceIn(0f, 1f)
                        else -> rect.top + rect.height() * 0.38f
                    }
                    hasFace = true
                    subjects.add(
                        DetectedSubject(
                            label = "person",
                            zhLabel = if (leftEye != null || rightEye != null) "人像 · 眼部" else "人像",
                            confidence = 0.96f,
                            box = rect,
                            anchorX = eyeX,
                            anchorY = eyeY,
                            isPerson = true
                        )
                    )
                }
                faceLatch.countDown()
            }
            .addOnFailureListener { faceLatch.countDown() }
        faceLatch.await(160, TimeUnit.MILLISECONDS)

        // 2. ONNX Runtime YOLO11 目标检测（640x640 Letterbox + 严格误检门控）
        val yoloObjects = runYolo(uprightBitmap, track)
        for (obj in yoloObjects) {
            if (obj.isPerson && hasFace) continue
            subjects.add(obj)
        }

        // 3. ML Kit 离线场景语义 + 室内互斥门控（杜绝白纸/书桌被误报为晴空/霞光）
        val sceneTags = mutableSetOf<String>()
        val displayTags = mutableListOf<String>()
        if (runSceneLabels) {
            val labelLatch = CountDownLatch(1)
            val rawLabels = mutableListOf<Pair<String, Float>>()
            imageLabeler.process(mlImage)
                .addOnSuccessListener { labels ->
                    for (l in labels) {
                        rawLabels.add(l.text.lowercase() to l.confidence)
                    }
                    labelLatch.countDown()
                }
                .addOnFailureListener { labelLatch.countDown() }
            labelLatch.await(140, TimeUnit.MILLISECONDS)

            val hasYoloIndoor = yoloObjects.any { it.label in INDOOR_EVIDENCE_CLASSES && it.confidence >= 0.50f }
            val hasLabelIndoor = rawLabels.any { (txt, conf) ->
                conf >= 0.55f && INDOOR_KEYWORDS.any { txt.contains(it) }
            }
            val isIndoor = hasYoloIndoor || hasLabelIndoor

            if (isIndoor) {
                sceneTags.add("indoor")
                if (rawLabels.any { it.first.contains("paper") || it.first.contains("desk") || it.first.contains("book") }) {
                    sceneTags.add("desk")
                    displayTags.add("桌面静物")
                } else {
                    displayTags.add("质感静物")
                }
            }

            for ((txt, conf) in rawLabels) {
                when {
                    listOf("food", "dish", "meal", "cuisine", "cake", "dessert", "fruit").any { txt.contains(it) } -> {
                        sceneTags.add("food"); displayTags.add("美食料理")
                    }
                    listOf("coffee", "tea", "drink", "cup", "mug").any { txt.contains(it) } -> {
                        sceneTags.add("coffee"); displayTags.add("咖啡饮品")
                    }
                    listOf("cat", "dog", "pet", "bird", "animal").any { txt.contains(it) } -> {
                        sceneTags.add(if (txt.contains("bird")) "bird" else "cat")
                        displayTags.add(if (txt.contains("bird")) "飞鸟" else "萌宠")
                    }
                    listOf("flower", "petal", "plant", "leaf", "tree").any { txt.contains(it) } -> {
                        sceneTags.add("flower"); displayTags.add("花卉绿植")
                    }
                    listOf("building", "architecture", "skyscraper", "tower", "bridge").any { txt.contains(it) } -> {
                        sceneTags.add("architecture"); displayTags.add("建筑几何")
                    }
                    listOf("street", "road", "car", "traffic", "city").any { txt.contains(it) } -> {
                        sceneTags.add("street"); displayTags.add("街头人文")
                    }
                    listOf("night", "neon", "lamp", "light").any { txt.contains(it) } && conf >= 0.65f -> {
                        sceneTags.add("night"); displayTags.add("夜色光影")
                    }
                    !isIndoor && listOf("mountain", "hill", "valley", "peak").any { txt.contains(it) } -> {
                        sceneTags.add("mountain"); displayTags.add("山峦")
                    }
                    !isIndoor && listOf("water", "sea", "ocean", "lake", "river", "beach").any { txt.contains(it) } -> {
                        sceneTags.add("water"); displayTags.add("水境")
                    }
                    !isIndoor && listOf("sunset", "sunrise", "dusk", "afterglow").any { txt.contains(it) } && conf >= 0.70f -> {
                        sceneTags.add("sunset"); displayTags.add("霞光")
                    }
                }
            }
        }

        if (runSceneLabels) {
            sceneVoteWindow.addLast(sceneTags.toSet())
            while (sceneVoteWindow.size > 3) sceneVoteWindow.removeFirst()
            val requireConsensus = sceneVoteWindow.size >= 2
            val voted = if (!requireConsensus) {
                sceneTags.toSet()
            } else {
                sceneTags.filterTo(mutableSetOf()) { tag ->
                    tag == "indoor" || tag == "desk" || sceneVoteWindow.count { tag in it } >= 2
                }
            }
            lastConsensusTags = voted
            lastConsensusDisplay = displayTags.distinct().take(3)
        }

        val finalSceneTags = if (runSceneLabels) lastConsensusTags else lastConsensusTags
        val finalDisplay = (if (runSceneLabels) lastConsensusDisplay else lastConsensusDisplay).toMutableList()
        val hasPerson = hasFace || subjects.any { it.isPerson }
        val hasAnimal = subjects.any { it.isAnimal }
        if (hasPerson && !finalDisplay.contains("人物")) finalDisplay.add(0, "人物")
        if (hasAnimal && !finalDisplay.contains("萌宠")) finalDisplay.add(0, "萌宠")

        return FrameAnalysisResult(
            subjects = subjects,
            sceneTags = finalSceneTags,
            displayTags = finalDisplay.distinct().take(3),
            hasPerson = hasPerson,
            hasAnimal = hasAnimal
        )
    }

    private fun runYolo(bitmap: Bitmap, track: AIModelTrack): List<DetectedSubject> {
        val session = getOrLoadYolo(track) ?: return emptyList()
        val inputSize = 640
        val srcW = bitmap.width.toFloat()
        val srcH = bitmap.height.toFloat()
        val scale = min(inputSize / srcW, inputSize / srcH)
        val scaledW = (srcW * scale).toInt().coerceAtLeast(1)
        val scaledH = (srcH * scale).toInt().coerceAtLeast(1)
        val padX = (inputSize - scaledW) / 2
        val padY = (inputSize - scaledH) / 2

        val scaled = Bitmap.createScaledBitmap(bitmap, scaledW, scaledH, true)
        val pixels = IntArray(scaledW * scaledH)
        scaled.getPixels(pixels, 0, scaledW, 0, 0, scaledW, scaledH)
        if (scaled !== bitmap) scaled.recycle()

        val planeSize = inputSize * inputSize
        val floatData = FloatArray(3 * planeSize) { 114f / 255f }
        for (y in 0 until scaledH) {
            val dstRow = (y + padY) * inputSize + padX
            val srcRow = y * scaledW
            for (x in 0 until scaledW) {
                val p = pixels[srcRow + x]
                val idx = dstRow + x
                floatData[idx] = ((p shr 16) and 0xFF) / 255f
                floatData[planeSize + idx] = ((p shr 8) and 0xFF) / 255f
                floatData[2 * planeSize + idx] = (p and 0xFF) / 255f
            }
        }

        val results = mutableListOf<DetectedSubject>()
        try {
            val shape = longArrayOf(1, 3, inputSize.toLong(), inputSize.toLong())
            OnnxTensor.createTensor(env, FloatBuffer.wrap(floatData), shape).use { tensor ->
                val inputName = session.inputNames.first()
                session.run(mapOf(inputName to tensor)).use { output ->
                    @Suppress("UNCHECKED_CAST")
                    val raw = output[0].value as? Array<Array<FloatArray>> ?: return emptyList()
                    val feat = raw[0] // [84, 8400]
                    if (feat.size < 84) return emptyList()
                    val numBoxes = feat[0].size

                    val rawCandidates = mutableListOf<DetectedSubject>()
                    for (i in 0 until numBoxes) {
                        var bestClass = -1
                        var bestConf = 0f
                        for (c in 0 until 80) {
                            val score = feat[4 + c][i]
                            if (score > bestConf) {
                                bestConf = score
                                bestClass = c
                            }
                        }
                        if (bestClass < 0 || bestClass >= COCO_LABELS.size) continue
                        val label = COCO_LABELS[bestClass]
                        val isNoisy = label in NOISY_SMALL_CLASSES
                        val isFurniture = label in BG_FURNITURE_CLASSES
                        val isPerson = label == "person"
                        val isAnimal = label in ANIMAL_CLASSES

                        val minConf = when {
                            isNoisy -> 0.78f
                            isFurniture -> 0.62f
                            isPerson || isAnimal -> 0.48f
                            else -> 0.56f
                        }
                        if (bestConf < minConf) continue

                        val cx = feat[0][i]
                        val cy = feat[1][i]
                        val bw = feat[2][i]
                        val bh = feat[3][i]
                        val x1 = ((cx - bw * 0.5f - padX) / scaledW).coerceIn(0f, 1f)
                        val y1 = ((cy - bh * 0.5f - padY) / scaledH).coerceIn(0f, 1f)
                        val x2 = ((cx + bw * 0.5f - padX) / scaledW).coerceIn(0f, 1f)
                        val y2 = ((cy + bh * 0.5f - padY) / scaledH).coerceIn(0f, 1f)
                        val w = x2 - x1
                        val h = y2 - y1
                        if (w < 0.04f || h < 0.04f) continue
                        if (isFurniture && w * h > 0.62f) continue

                        val box = RectF(x1, y1, x2, y2)
                        val anchorY = when {
                            isPerson -> box.top + box.height() * 0.24f
                            isAnimal -> box.top + box.height() * 0.34f
                            else -> box.centerY()
                        }
                        rawCandidates.add(
                            DetectedSubject(
                                label = label,
                                zhLabel = COCO_ZH_MAP[label] ?: label,
                                confidence = bestConf,
                                box = box,
                                anchorX = box.centerX(),
                                anchorY = anchorY,
                                isPerson = isPerson,
                                isAnimal = isAnimal,
                                isBackgroundFurniture = isFurniture
                            )
                        )
                    }

                    // Greedy NMS
                    rawCandidates.sortByDescending { it.confidence }
                    for (cand in rawCandidates) {
                        val overlap = results.any { iou(it.box, cand.box) > 0.48f }
                        if (!overlap) {
                            results.add(cand)
                            if (results.size >= 8) break
                        }
                    }
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "YOLO inference skipped: ${e.message}")
        }
        return results
    }

    /**
     * 按需懒加载 DepthAnythingV2 ONNX 深度图推理（拍完立刻释放 Session，零日常内存/发热负担）
     */
    fun estimateDepthMapOnDemand(bitmap: Bitmap, useBaseUltra: Boolean = false): FloatArray? {
        val assetPath = if (useBaseUltra) "models/depth_anything_v2_base.onnx" else "models/depth_anything_v2_small.onnx"
        val size = if (useBaseUltra) 518 else 392
        val modelFile = extractAssetToCache(assetPath)
            ?: extractAssetToCache("models/depth_anything_v2_small.onnx")
            ?: return null

        val scaled = Bitmap.createScaledBitmap(bitmap, size, size, true)
        val pixels = IntArray(size * size)
        scaled.getPixels(pixels, 0, size, 0, 0, size, size)
        if (scaled !== bitmap) scaled.recycle()

        val plane = size * size
        val input = FloatArray(3 * plane)
        for (i in 0 until plane) {
            val p = pixels[i]
            input[i] = ((p shr 16) and 0xFF) / 255f
            input[plane + i] = ((p shr 8) and 0xFF) / 255f
            input[2 * plane + i] = (p and 0xFF) / 255f
        }

        return try {
            val opts = OrtSession.SessionOptions().apply { setIntraOpNumThreads(4) }
            env.createSession(modelFile.absolutePath, opts).use { session ->
                val shape = longArrayOf(1, 3, size.toLong(), size.toLong())
                OnnxTensor.createTensor(env, FloatBuffer.wrap(input), shape).use { tensor ->
                    session.run(mapOf(session.inputNames.first() to tensor)).use { out ->
                        @Suppress("UNCHECKED_CAST")
                        val map3d = out[0].value as? Array<Array<FloatArray>> ?: return null
                        val flat = FloatArray(size * size)
                        var idx = 0
                        for (y in 0 until size) {
                            for (x in 0 until size) {
                                flat[idx++] = map3d[0][y][x]
                            }
                        }
                        flat
                    }
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "DepthAnythingV2 inference failed: ${e.message}")
            null
        }
    }

    /**
     * AI 暗房按需 Real-ESRGAN x2plus 2× 超分辨率重构（分块无缝拼合，用完即释放显存）
     */
    fun runDarkroomSuperRes2x(source: Bitmap): Bitmap {
        val modelFile = extractAssetToCache("models/realesrgan_x2.onnx") ?: return source
        // 限制最大输入边 768px 以保证手机端 2–4 秒内完成 2× 1536px 高清重建
        val maxIn = 768
        val workBmp = if (max(source.width, source.height) > maxIn) {
            val s = maxIn.toFloat() / max(source.width, source.height)
            Bitmap.createScaledBitmap(source, (source.width * s).toInt(), (source.height * s).toInt(), true)
        } else source

        val tile = 256
        val outW = workBmp.width * 2
        val outH = workBmp.height * 2
        val result = Bitmap.createBitmap(outW, outH, Bitmap.Config.ARGB_8888)
        val outPixels = IntArray(outW * outH)

        try {
            val opts = OrtSession.SessionOptions().apply { setIntraOpNumThreads(4) }
            env.createSession(modelFile.absolutePath, opts).use { session ->
                val inputName = session.inputNames.first()
                var ty = 0
                while (ty < workBmp.height) {
                    var tx = 0
                    while (tx < workBmp.width) {
                        val cw = min(tile, workBmp.width - tx)
                        val ch = min(tile, workBmp.height - ty)
                        val patch = Bitmap.createBitmap(tile, tile, Bitmap.Config.ARGB_8888)
                        val rawPatch = IntArray(cw * ch)
                        workBmp.getPixels(rawPatch, 0, cw, tx, ty, cw, ch)
                        patch.setPixels(rawPatch, 0, cw, 0, 0, cw, ch)

                        val patchPixels = IntArray(tile * tile)
                        patch.getPixels(patchPixels, 0, tile, 0, 0, tile, tile)
                        patch.recycle()

                        val plane = tile * tile
                        val buf = FloatArray(3 * plane)
                        for (i in 0 until plane) {
                            val p = patchPixels[i]
                            buf[i] = ((p shr 16) and 0xFF) / 255f
                            buf[plane + i] = ((p shr 8) and 0xFF) / 255f
                            buf[2 * plane + i] = (p and 0xFF) / 255f
                        }

                        OnnxTensor.createTensor(env, FloatBuffer.wrap(buf), longArrayOf(1, 3, 256, 256)).use { tensor ->
                            session.run(mapOf(inputName to tensor)).use { out ->
                                @Suppress("UNCHECKED_CAST")
                                val enh = out[0].value as Array<Array<Array<FloatArray>>>
                                val rPlane = enh[0][0]
                                val gPlane = enh[0][1]
                                val bPlane = enh[0][2]
                                val validW = cw * 2
                                val validH = ch * 2
                                for (py in 0 until validH) {
                                    val dstRow = (ty * 2 + py) * outW + tx * 2
                                    for (px in 0 until validW) {
                                        val r = (rPlane[py][px] * 255f).toInt().coerceIn(0, 255)
                                        val g = (gPlane[py][px] * 255f).toInt().coerceIn(0, 255)
                                        val b = (bPlane[py][px] * 255f).toInt().coerceIn(0, 255)
                                        outPixels[dstRow + px] = Color.rgb(r, g, b)
                                    }
                                }
                            }
                        }
                        tx += tile
                    }
                    ty += tile
                }
            }
            result.setPixels(outPixels, 0, outW, 0, 0, outW, outH)
            return result
        } catch (e: Exception) {
            Log.w(TAG, "Real-ESRGAN failed: ${e.message}")
            result.recycle()
            return source
        } finally {
            if (workBmp !== source) workBmp.recycle()
        }
    }

    fun close() {
        synchronized(modelLock) {
            activeYoloSession?.close()
            activeYoloSession = null
        }
        faceDetector.close()
        imageLabeler.close()
    }

    private fun iou(a: RectF, b: RectF): Float {
        val x1 = max(a.left, b.left)
        val y1 = max(a.top, b.top)
        val x2 = min(a.right, b.right)
        val y2 = min(a.bottom, b.bottom)
        val inter = max(0f, x2 - x1) * max(0f, y2 - y1)
        val union = a.width() * a.height() + b.width() * b.height() - inter
        return if (union > 0f) inter / union else 0f
    }

    companion object {
        private const val TAG = "GSOnnxVision"

        private val ANIMAL_CLASSES = setOf("bird", "cat", "dog", "horse", "sheep", "cow", "elephant", "bear", "zebra", "giraffe")
        private val BG_FURNITURE_CLASSES = setOf("chair", "couch", "bed", "dining table", "toilet", "tv", "oven", "refrigerator", "sink", "bench", "microwave")
        private val NOISY_SMALL_CLASSES = setOf("scissors", "toothbrush", "knife", "fork", "spoon", "tie", "hair drier", "remote", "baseball bat", "kite", "frisbee", "skis", "snowboard", "toaster")
        private val INDOOR_EVIDENCE_CLASSES = setOf("keyboard", "mouse", "laptop", "tv", "book", "dining table", "chair", "couch", "bed", "cell phone", "remote")
        private val INDOOR_KEYWORDS = listOf("paper", "desk", "table", "room", "indoor", "office", "computer", "keyboard", "laptop", "screen", "book", "text", "handwriting", "pen", "furniture", "wall")

        private val COCO_LABELS = arrayOf(
            "person", "bicycle", "car", "motorcycle", "airplane", "bus", "train", "truck", "boat", "traffic light",
            "fire hydrant", "stop sign", "parking meter", "bench", "bird", "cat", "dog", "horse", "sheep", "cow",
            "elephant", "bear", "zebra", "giraffe", "backpack", "umbrella", "handbag", "tie", "suitcase", "frisbee",
            "skis", "snowboard", "sports ball", "kite", "baseball bat", "baseball glove", "skateboard", "surfboard", "tennis racket", "bottle",
            "wine glass", "cup", "fork", "knife", "spoon", "bowl", "banana", "apple", "sandwich", "orange",
            "broccoli", "carrot", "hot dog", "pizza", "donut", "cake", "chair", "couch", "potted plant", "bed",
            "dining table", "toilet", "tv", "laptop", "mouse", "remote", "keyboard", "cell phone", "microwave", "oven",
            "toaster", "sink", "refrigerator", "book", "clock", "vase", "scissors", "teddy bear", "hair drier", "toothbrush"
        )

        private val COCO_ZH_MAP = mapOf(
            "person" to "人物", "bicycle" to "单车", "car" to "汽车", "motorcycle" to "机车",
            "bird" to "飞鸟", "cat" to "猫咪", "dog" to "狗狗", "bottle" to "瓶器",
            "wine glass" to "酒杯", "cup" to "杯盏", "bowl" to "餐碗", "pizza" to "披萨",
            "cake" to "蛋糕", "potted plant" to "绿植", "laptop" to "电脑", "keyboard" to "键盘",
            "mouse" to "鼠标", "cell phone" to "手机", "book" to "书籍", "clock" to "时钟",
            "vase" to "花瓶", "teddy bear" to "玩偶", "backpack" to "背包", "umbrella" to "雨伞"
        )
    }
}
