package com.gs.guanzhen.camera

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.hardware.camera2.CaptureRequest
import android.media.AudioAttributes
import android.media.SoundPool
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log
import android.util.Range
import android.util.Size
import androidx.camera.camera2.interop.Camera2CameraControl
import androidx.camera.camera2.interop.CaptureRequestOptions
import androidx.camera.core.Camera
import androidx.camera.core.CameraSelector
import androidx.camera.core.FocusMeteringAction
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.core.SurfaceOrientedMeteringPointFactory
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.core.content.ContextCompat
import androidx.exifinterface.interfaces.ExifInterface
import androidx.lifecycle.LifecycleOwner
import com.gs.guanzhen.ai.CompositionEngine
import com.gs.guanzhen.ai.MotionSensorManager
import com.gs.guanzhen.ai.OnnxVisionEngine
import com.gs.guanzhen.ai.ThermalGovernor
import com.gs.guanzhen.ai.ThermalPolicy
import com.gs.guanzhen.core.AperturePreset
import com.gs.guanzhen.core.AspectRatioMode
import com.gs.guanzhen.core.CapturedPhotoItem
import com.gs.guanzhen.core.CompositionFeedback
import com.gs.guanzhen.core.FilmLUTCatalog
import com.gs.guanzhen.core.FilmOpticsSettings
import com.gs.guanzhen.core.FlashState
import com.gs.guanzhen.core.OpticalTelemetry
import com.gs.guanzhen.core.PerformanceMode
import com.gs.guanzhen.core.ShootingMode
import com.gs.guanzhen.core.ShootingTemplate
import com.gs.guanzhen.core.WatermarkStyle
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.roundToInt

/**
 * GS Frame Android 旗舰核心相机控制器（CameraX + Camera2 Pro Interop + 冰芯 2.0）
 */
class GSCameraController(private val context: Context) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val analysisExecutor = Executors.newSingleThreadExecutor()
    private val renderExecutor = Executors.newSingleThreadExecutor()
    private val isAnalyzing = AtomicBoolean(false)

    val motionManager = MotionSensorManager(context)
    val thermalGovernor = ThermalGovernor(context)
    val visionEngine = OnnxVisionEngine(context)
    val compositionEngine = CompositionEngine()
    val photoProcessor = PhotoProcessor(context, visionEngine)

    private var cameraProvider: ProcessCameraProvider? = null
    private var activeCamera: Camera? = null
    private var imageCapture: ImageCapture? = null
    private var currentSurfaceProvider: Preview.SurfaceProvider? = null
    private var currentLifecycleOwner: LifecycleOwner? = null

    private var soundPool: SoundPool? = null
    private var shutterSoundId: Int = 0

    // StateFlows consumed by Compose UI
    private val _feedback = MutableStateFlow(CompositionFeedback())
    val feedback: StateFlow<CompositionFeedback> = _feedback

    val thermalPolicy: StateFlow<ThermalPolicy> = thermalGovernor.policy

    private val _aspectRatio = MutableStateFlow(AspectRatioMode.FULL)
    val aspectRatio: StateFlow<AspectRatioMode> = _aspectRatio

    private val _shootingMode = MutableStateFlow(ShootingMode.PHOTO)
    val shootingMode: StateFlow<ShootingMode> = _shootingMode

    private val _aperturePreset = MutableStateFlow(AperturePreset.F14)
    val aperturePreset: StateFlow<AperturePreset> = _aperturePreset

    private val _flashState = MutableStateFlow(FlashState.AUTO)
    val flashState: StateFlow<FlashState> = _flashState

    private val _isBackCamera = MutableStateFlow(true)
    val isBackCamera: StateFlow<Boolean> = _isBackCamera

    private val _isAIEnabled = MutableStateFlow(true)
    val isAIEnabled: StateFlow<Boolean> = _isAIEnabled

    private val _isZenMode = MutableStateFlow(false)
    val isZenMode: StateFlow<Boolean> = _isZenMode

    private val _selectedTemplate = MutableStateFlow<ShootingTemplate?>(null)
    val selectedTemplate: StateFlow<ShootingTemplate?> = _selectedTemplate

    private val _syncTemplateParams = MutableStateFlow(true)
    val syncTemplateParams: StateFlow<Boolean> = _syncTemplateParams

    private val _selectedLutId = MutableStateFlow<String?>(FilmLUTCatalog.NATURAL_ID)
    val selectedLutId: StateFlow<String?> = _selectedLutId

    private val _optics = MutableStateFlow(FilmOpticsSettings())
    val optics: StateFlow<FilmOpticsSettings> = _optics

    private val _watermarkStyle = MutableStateFlow(WatermarkStyle.NONE)
    val watermarkStyle: StateFlow<WatermarkStyle> = _watermarkStyle

    private val _performanceMode = MutableStateFlow(PerformanceMode.BALANCED)
    val performanceMode: StateFlow<PerformanceMode> = _performanceMode

    private val _zoomRatio = MutableStateFlow(1.0f)
    val zoomRatio: StateFlow<Float> = _zoomRatio

    private val _minZoom = MutableStateFlow(1.0f)
    val minZoom: StateFlow<Float> = _minZoom

    private val _maxZoom = MutableStateFlow(8.0f)
    val maxZoom: StateFlow<Float> = _maxZoom

    private val _exposureBias = MutableStateFlow(0f)
    val exposureBias: StateFlow<Float> = _exposureBias

    private val _isManualMode = MutableStateFlow(false)
    val isManualMode: StateFlow<Boolean> = _isManualMode

    private val _manualISO = MutableStateFlow(200)
    val manualISO: StateFlow<Int> = _manualISO

    private val _manualShutterMs = MutableStateFlow(8.3f) // ~1/120s
    val manualShutterMs: StateFlow<Float> = _manualShutterMs

    private val _isCapturing = MutableStateFlow(false)
    val isCapturing: StateFlow<Boolean> = _isCapturing

    private val _toastMessage = MutableStateFlow<String?>(null)
    val toastMessage: StateFlow<String?> = _toastMessage

    private val _filmRoll = MutableStateFlow<List<CapturedPhotoItem>>(emptyList())
    val filmRoll: StateFlow<List<CapturedPhotoItem>> = _filmRoll

    private val _telemetry = MutableStateFlow(OpticalTelemetry())
    val telemetry: StateFlow<OpticalTelemetry> = _telemetry

    @Volatile private var previewWidth = 1080f
    @Volatile private var previewHeight = 1920f
    @Volatile private var overlayPaused = false
    private var lastDetectorMs = 0L
    private var lastSceneMs = 0L

    init {
        initShutterAudio()
    }

    private fun initShutterAudio() {
        try {
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            soundPool = SoundPool.Builder().setMaxStreams(2).setAudioAttributes(attrs).build()
            context.assets.openFd("Sounds/shutter_leica_m.wav").use { afd ->
                shutterSoundId = soundPool?.load(afd, 1) ?: 0
            }
        } catch (_: Exception) {
            shutterSoundId = 0
        }
    }

    fun start(owner: LifecycleOwner, surfaceProvider: Preview.SurfaceProvider) {
        currentLifecycleOwner = owner
        currentSurfaceProvider = surfaceProvider
        motionManager.start()
        val future = ProcessCameraProvider.getInstance(context)
        future.addListener({
            cameraProvider = future.get()
            bindUseCases()
        }, ContextCompat.getMainExecutor(context))
    }

    fun updateViewportSize(w: Float, h: Float, displayRotation: Int) {
        if (w > 10f && h > 10f) {
            previewWidth = w
            previewHeight = h
        }
        motionManager.displayRotation = displayRotation
    }

    fun setOverlayPaused(paused: Boolean) {
        overlayPaused = paused
        if (!paused) thermalGovernor.wakeUp()
    }

    @Suppress("DEPRECATION")
    private fun bindUseCases() {
        val provider = cameraProvider ?: return
        val owner = currentLifecycleOwner ?: return
        val surfProvider = currentSurfaceProvider ?: return

        provider.unbindAll()

        val selector = if (_isBackCamera.value) {
            CameraSelector.DEFAULT_BACK_CAMERA
        } else {
            CameraSelector.DEFAULT_FRONT_CAMERA
        }

        val preview = Preview.Builder()
            .build()
            .also { it.setSurfaceProvider(surfProvider) }

        val capture = ImageCapture.Builder()
            .setCaptureMode(ImageCapture.CAPTURE_MODE_MAXIMIZE_QUALITY)
            .setFlashMode(
                when (_flashState.value) {
                    FlashState.ON -> ImageCapture.FLASH_MODE_ON
                    FlashState.OFF -> ImageCapture.FLASH_MODE_OFF
                    FlashState.AUTO -> ImageCapture.FLASH_MODE_AUTO
                }
            )
            .build()
        imageCapture = capture

        val analysis = ImageAnalysis.Builder()
            .setTargetResolution(Size(960, 720))
            .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
            .setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_RGBA_8888)
            .build()

        analysis.setAnalyzer(analysisExecutor) { proxy ->
            processLiveFrame(proxy)
        }

        try {
            val cam = provider.bindToLifecycle(owner, selector, preview, capture, analysis)
            activeCamera = cam
            cam.cameraInfo.zoomState.observe(owner) { zs ->
                _minZoom.value = zs.minZoomRatio
                _maxZoom.value = zs.maxZoomRatio.coerceAtMost(10f)
                _zoomRatio.value = zs.zoomRatio
                _telemetry.value = _telemetry.value.copy(
                    focalMM = (24f * zs.zoomRatio).roundToInt().coerceAtLeast(13)
                )
            }
        } catch (e: Exception) {
            Log.e("GSCamera", "Camera bind failed: ${e.message}")
        }
    }

    private fun processLiveFrame(imageProxy: ImageProxy) {
        try {
            if (overlayPaused || !_isAIEnabled.value) {
                return
            }

            thermalGovernor.updateMotion(motionManager.latestAngularSpeed)
            val policy = thermalGovernor.policy.value
            val now = System.currentTimeMillis()
            val shouldDetect = (now - lastDetectorMs) >= policy.detectorIntervalMs

            // 即使非检测帧，也以 60Hz 更新水平仪状态
            if (!shouldDetect) {
                val cur = _feedback.value
                val h = motionManager.latestHorizon
                if (cur.horizon != h) {
                    _feedback.value = cur.copy(horizon = h)
                }
                return
            }
            if (!isAnalyzing.compareAndSet(false, true)) return
            lastDetectorMs = now

            try {
                val runScene = (now - lastSceneMs) >= policy.sceneIntervalMs
                if (runScene) lastSceneMs = now

                val rawBitmap = imageProxy.toBitmap()
                val rot = imageProxy.imageInfo.rotationDegrees
                val upright = if (rot != 0 || !_isBackCamera.value) {
                    val m = Matrix().apply {
                        if (rot != 0) postRotate(rot.toFloat())
                        if (!_isBackCamera.value) postScale(-1f, 1f)
                    }
                    val rotated = Bitmap.createBitmap(rawBitmap, 0, 0, rawBitmap.width, rawBitmap.height, m, true)
                    rawBitmap.recycle()
                    rotated
                } else rawBitmap

                val analysis = visionEngine.analyzeUprightFrame(
                    uprightBitmap = upright,
                    track = policy.detectorTrack,
                    runSceneLabels = runScene
                )
                upright.recycle()

                val fb = compositionEngine.evaluate(
                    analysis = analysis,
                    horizon = motionManager.latestHorizon,
                    manualTemplate = _selectedTemplate.value,
                    aspectRatioMode = _aspectRatio.value,
                    viewW = previewWidth,
                    viewH = previewHeight
                )
                _feedback.value = fb
            } finally {
                isAnalyzing.set(false)
            }
        } catch (e: Exception) {
            Log.w("GSCamera", "Frame analyze skipped: ${e.message}")
        } finally {
            imageProxy.close()
        }
    }

    fun selectTemplate(template: ShootingTemplate?) {
        thermalGovernor.wakeUp()
        _selectedTemplate.value = template
        if (template != null && _syncTemplateParams.value) {
            setZoom(template.recommendedZoom)
            _aspectRatio.value = template.preferredAspectRatio
            _shootingMode.value = template.recommendedMode
            template.recommendedAperture?.let { _aperturePreset.value = it }
            _selectedLutId.value = template.recommendedLUTID
            showToast("已套用「${template.name}」模板与光学参数")
        } else if (template == null) {
            showToast("已切回 AI 自动识别场景")
        }
    }

    fun setSyncTemplateParams(enabled: Boolean) {
        _syncTemplateParams.value = enabled
    }

    fun setLut(lutId: String?) {
        thermalGovernor.wakeUp()
        _selectedLutId.value = lutId ?: FilmLUTCatalog.NATURAL_ID
    }

    fun updateOptics(optics: FilmOpticsSettings) {
        _optics.value = optics
    }

    fun setAspectRatio(mode: AspectRatioMode) {
        thermalGovernor.wakeUp()
        _aspectRatio.value = mode
    }

    fun cycleAspectRatio() {
        setAspectRatio(_aspectRatio.value.next())
    }

    fun setShootingMode(mode: ShootingMode) {
        thermalGovernor.wakeUp()
        _shootingMode.value = mode
    }

    fun setAperturePreset(preset: AperturePreset) {
        _aperturePreset.value = preset
    }

    fun setWatermarkStyle(style: WatermarkStyle) {
        _watermarkStyle.value = style
    }

    fun setPerformanceMode(mode: PerformanceMode) {
        _performanceMode.value = mode
        thermalGovernor.setUserMode(mode)
    }

    fun toggleAI() {
        _isAIEnabled.value = !_isAIEnabled.value
    }

    fun toggleZenMode() {
        _isZenMode.value = !_isZenMode.value
    }

    fun cycleFlash() {
        val next = when (_flashState.value) {
            FlashState.AUTO -> FlashState.ON
            FlashState.ON -> FlashState.OFF
            FlashState.OFF -> FlashState.AUTO
        }
        _flashState.value = next
        imageCapture?.flashMode = when (next) {
            FlashState.ON -> ImageCapture.FLASH_MODE_ON
            FlashState.OFF -> ImageCapture.FLASH_MODE_OFF
            FlashState.AUTO -> ImageCapture.FLASH_MODE_AUTO
        }
    }

    fun flipCamera() {
        thermalGovernor.wakeUp()
        _isBackCamera.value = !_isBackCamera.value
        compositionEngine.unlockTarget()
        bindUseCases()
    }

    fun setZoom(ratio: Float) {
        val clamped = ratio.coerceIn(_minZoom.value, _maxZoom.value)
        activeCamera?.cameraControl?.setZoomRatio(clamped)
        _zoomRatio.value = clamped
    }

    fun tapToFocus(normX: Float, normY: Float) {
        thermalGovernor.wakeUp()
        val cam = activeCamera ?: return
        val factory = SurfaceOrientedMeteringPointFactory(1f, 1f)
        val pt = factory.createPoint(normX, normY)
        val action = FocusMeteringAction.Builder(pt, FocusMeteringAction.FLAG_AF or FocusMeteringAction.FLAG_AE)
            .setAutoCancelDuration(4, TimeUnit.SECONDS)
            .build()
        cam.cameraControl.startFocusAndMetering(action)
    }

    fun doubleTapLockTarget(normX: Float, normY: Float) {
        thermalGovernor.wakeUp()
        compositionEngine.lockTargetAt(normX, normY, _feedback.value.subjectLabel)
        playHaptic(18L)
        showToast("已锁定 AI 主体追踪")
    }

    fun unlockTarget() {
        compositionEngine.unlockTarget()
    }

    fun setExposureBias(ev: Float) {
        val cam = activeCamera ?: return
        val range = cam.cameraInfo.exposureState.exposureCompensationRange
        val step = cam.cameraInfo.exposureState.exposureCompensationStep.toFloat().coerceAtLeast(0.1f)
        val idx = (ev / step).roundToInt().coerceIn(range.lower, range.upper)
        cam.cameraControl.setExposureCompensationIndex(idx)
        val actualEv = idx * step
        _exposureBias.value = actualEv
        _telemetry.value = _telemetry.value.copy(exposureBias = actualEv)
    }

    @SuppressLint("UnsafeOptInUsageError")
    fun applyManualProSettings(enabled: Boolean, iso: Int, shutterMs: Float) {
        _isManualMode.value = enabled
        _manualISO.value = iso
        _manualShutterMs.value = shutterMs
        val cam = activeCamera ?: return
        val c2Control = Camera2CameraControl.from(cam.cameraControl)
        val builder = CaptureRequestOptions.Builder()
        if (enabled) {
            builder.setCaptureRequestOption(CaptureRequest.CONTROL_AE_MODE, CaptureRequest.CONTROL_AE_MODE_OFF)
            builder.setCaptureRequestOption(CaptureRequest.SENSOR_SENSITIVITY, iso.coerceIn(50, 3200))
            val expNs = (shutterMs * 1_000_000.0).toLong().coerceIn(100_000L, 1_000_000_000L)
            builder.setCaptureRequestOption(CaptureRequest.SENSOR_EXPOSURE_TIME, expNs)
            val denom = (1000f / shutterMs.coerceAtLeast(0.25f)).roundToInt().coerceAtLeast(1)
            _telemetry.value = _telemetry.value.copy(
                iso = iso,
                shutterLabel = if (shutterMs < 500f) "1/${denom}s" else String.format("%.1fs", shutterMs / 1000f)
            )
        } else {
            builder.setCaptureRequestOption(CaptureRequest.CONTROL_AE_MODE, CaptureRequest.CONTROL_AE_MODE_ON)
        }
        c2Control.setCaptureRequestOptions(builder.build())
    }

    fun capturePhoto(onShutterFlash: () -> Unit) {
        val capture = imageCapture ?: return
        if (_isCapturing.value) return
        _isCapturing.value = true
        thermalGovernor.wakeUp()
        onShutterFlash()
        playShutterSoundAndHaptic()

        val tempFile = File(context.cacheDir, "gs_raw_${System.currentTimeMillis()}.jpg")
        val outputOptions = ImageCapture.OutputFileOptions.Builder(tempFile).build()
        val snapMode = _shootingMode.value
        val snapAperture = _aperturePreset.value
        val snapLut = _selectedLutId.value
        val snapOptics = _optics.value
        val snapRatio = _aspectRatio.value
        val snapWatermark = _watermarkStyle.value
        val snapFb = _feedback.value
        val snapTel = _telemetry.value
        val snapUltraDepth = _performanceMode.value == PerformanceMode.EXTREME

        capture.takePicture(
            outputOptions,
            renderExecutor,
            object : ImageCapture.OnImageSavedCallback {
                override fun onImageSaved(outputFileResults: ImageCapture.OutputFileResults) {
                    try {
                        val raw = decodeOrientedBitmap(tempFile)
                        if (raw != null) {
                            val exifSummary = "${snapTel.focalMM}mm · ${if (snapMode == ShootingMode.APERTURE) snapAperture.label else snapTel.apertureLabel} · ${snapTel.shutterLabel} · ISO ${snapTel.iso}"
                            val item = photoProcessor.processAndSave(
                                sourceBitmap = raw,
                                shootingMode = snapMode,
                                aperturePreset = snapAperture,
                                lutId = snapLut,
                                optics = snapOptics,
                                aspectRatioMode = snapRatio,
                                watermarkStyle = snapWatermark,
                                templateName = snapFb.activeTemplate.name,
                                score = snapFb.score,
                                critique = snapFb.activeTemplate.shootingTip,
                                exifSummary = exifSummary,
                                useUltraDepth = snapUltraDepth
                            )
                            raw.recycle()
                            scope.launch {
                                _filmRoll.value = listOf(item) + _filmRoll.value
                                _isCapturing.value = false
                                showToast("已保存至系统相册 · ${item.lutName}")
                            }
                        } else {
                            scope.launch {
                                _isCapturing.value = false
                                showToast("成片解码失败，请重试")
                            }
                        }
                    } catch (e: Exception) {
                        Log.e("GSCamera", "Post-process error: ${e.message}")
                        scope.launch {
                            _isCapturing.value = false
                            showToast("成片保存异常")
                        }
                    } finally {
                        tempFile.delete()
                    }
                }

                override fun onError(exception: ImageCaptureException) {
                    tempFile.delete()
                    scope.launch {
                        _isCapturing.value = false
                        showToast("拍摄失败，请重试")
                    }
                }
            }
        )
    }

    fun runDarkroomSuperRes(item: CapturedPhotoItem, onDone: (CapturedPhotoItem?) -> Unit) {
        renderExecutor.execute {
            try {
                val src = BitmapFactory.decodeFile(item.filePath) ?: run {
                    scope.launch { onDone(null) }
                    return@execute
                }
                val enhanced = visionEngine.runDarkroomSuperRes2x(src)
                src.recycle()
                val updated = photoProcessor.processAndSave(
                    sourceBitmap = enhanced,
                    shootingMode = ShootingMode.PHOTO,
                    aperturePreset = _aperturePreset.value,
                    lutId = FilmLUTCatalog.NATURAL_ID,
                    optics = _optics.value,
                    aspectRatioMode = AspectRatioMode.FULL,
                    watermarkStyle = WatermarkStyle.NONE,
                    templateName = "${item.templateName} · AI 超分 2×",
                    score = item.score,
                    critique = item.critique,
                    exifSummary = "${item.exifSummary} · Real-ESRGAN 2×"
                )
                enhanced.recycle()
                scope.launch {
                    _filmRoll.value = listOf(updated) + _filmRoll.value
                    showToast("AI 暗房 2× 超分已存至相册")
                    onDone(updated)
                }
            } catch (_: Exception) {
                scope.launch { onDone(null) }
            }
        }
    }

    private fun decodeOrientedBitmap(file: File): Bitmap? {
        val raw = BitmapFactory.decodeFile(file.absolutePath) ?: return null
        val exif = ExifInterface(file.absolutePath)
        val orient = exif.getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)
        val matrix = Matrix()
        when (orient) {
            ExifInterface.ORIENTATION_ROTATE_90 -> matrix.postRotate(90f)
            ExifInterface.ORIENTATION_ROTATE_180 -> matrix.postRotate(180f)
            ExifInterface.ORIENTATION_ROTATE_270 -> matrix.postRotate(270f)
            ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> matrix.postScale(-1f, 1f)
            else -> return raw
        }
        val rotated = Bitmap.createBitmap(raw, 0, 0, raw.width, raw.height, matrix, true)
        raw.recycle()
        return rotated
    }

    private fun playShutterSoundAndHaptic() {
        if (shutterSoundId != 0) {
            soundPool?.play(shutterSoundId, 0.85f, 0.85f, 1, 0, 1.0f)
        }
        playHaptic(22L)
    }

    @Suppress("DEPRECATION")
    private fun playHaptic(ms: Long) {
        try {
            val vib = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                (context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
            } else {
                context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }
            vib.vibrate(VibrationEffect.createOneShot(ms, VibrationEffect.DEFAULT_AMPLITUDE))
        } catch (_: Exception) {
        }
    }

    fun showToast(msg: String) {
        _toastMessage.value = msg
        scope.launch {
            delay(2200)
            if (_toastMessage.value == msg) _toastMessage.value = null
        }
    }

    fun release() {
        motionManager.stop()
        visionEngine.close()
        soundPool?.release()
        analysisExecutor.shutdownNow()
        renderExecutor.shutdownNow()
        scope.cancel()
    }
}
