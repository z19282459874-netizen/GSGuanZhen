package com.gs.guanzhen.ui

import android.app.Activity
import android.content.pm.ActivityInfo
import android.graphics.BitmapFactory
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.detectTransformGestures
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Cameraswitch
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.FlashAuto
import androidx.compose.material.icons.rounded.FlashOff
import androidx.compose.material.icons.rounded.FlashOn
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.List
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.PhotoLibrary
import androidx.compose.material.icons.rounded.ScreenRotation
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material.icons.rounded.Visibility
import androidx.compose.material.icons.rounded.VisibilityOff
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.LocalLifecycleOwner
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.content.ContextCompat
import com.gs.guanzhen.camera.GSCameraController
import com.gs.guanzhen.core.AperturePreset
import com.gs.guanzhen.core.AspectRatioMode
import com.gs.guanzhen.core.FilmLUTCatalog
import com.gs.guanzhen.core.FlashState
import com.gs.guanzhen.core.GSTheme
import com.gs.guanzhen.core.ShootingMode
import com.gs.guanzhen.render.GL3DLUTPreviewView
import kotlinx.coroutines.delay
import kotlin.math.abs
import kotlin.math.roundToInt

/**
 * GS Frame v8.2 Android 主相机界面
 * - OpenGL ES 3.0 实时 65³ 3D LUT 零拷贝取景
 * - 竖屏标准液态玻璃控制台 & 横屏专业电影监视器左右分栏布局（零重启无缝切换）
 */
@Composable
fun CameraScreen(controller: GSCameraController) {
    val context = LocalContext.current
    val lifecycleOwner = LocalLifecycleOwner.current
    val density = LocalDensity.current

    val feedback by controller.feedback.collectAsState()
    val aspectRatio by controller.aspectRatio.collectAsState()
    val shootingMode by controller.shootingMode.collectAsState()
    val aperturePreset by controller.aperturePreset.collectAsState()
    val flashState by controller.flashState.collectAsState()
    val isAIEnabled by controller.isAIEnabled.collectAsState()
    val isZenMode by controller.isZenMode.collectAsState()
    val selectedTemplate by controller.selectedTemplate.collectAsState()
    val selectedLutId by controller.selectedLutId.collectAsState()
    val optics by controller.optics.collectAsState()
    val zoomRatio by controller.zoomRatio.collectAsState()
    val minZoom by controller.minZoom.collectAsState()
    val maxZoom by controller.maxZoom.collectAsState()
    val isCapturing by controller.isCapturing.collectAsState()
    val captureProgress by controller.captureProgressText.collectAsState()
    val longExpPreview by controller.longExposurePreview.collectAsState()
    val proAssistOverlay by controller.proAssistOverlay.collectAsState()
    val isLightTrailMode by controller.isLightTrailMode.collectAsState()
    val toastMsg by controller.toastMessage.collectAsState()
    val filmRoll by controller.filmRoll.collectAsState()
    val thermalPolicy by controller.thermalPolicy.collectAsState()
    val telemetry by controller.telemetry.collectAsState()

    var showStyleLibrary by remember { mutableStateOf(false) }
    var showProDrawer by remember { mutableStateOf(false) }
    var showFilmRoll by remember { mutableStateOf(false) }
    var showSettings by remember { mutableStateOf(false) }
    var showChecklist by remember { mutableStateOf(false) }
    var showPrecisionDial by remember { mutableStateOf(false) }
    var dialParamIdx by remember { mutableIntStateOf(0) } // 0=EV, 1=ZOOM, 2=LUT
    var isOrientationLocked by remember { mutableStateOf(false) }
    var shutterFlash by remember { mutableStateOf(false) }
    var focusIndicator by remember { mutableStateOf<Offset?>(null) }

    val activity = context as? Activity

    val glPreview = remember { GL3DLUTPreviewView(context) }

    LaunchedEffect(selectedLutId, optics) {
        glPreview.updateLook(selectedLutId, optics, isToneEnabled = true)
    }

    LaunchedEffect(showStyleLibrary, showFilmRoll, showSettings) {
        controller.setOverlayPaused(showStyleLibrary || showFilmRoll || showSettings)
    }

    LaunchedEffect(focusIndicator) {
        if (focusIndicator != null) {
            delay(1600)
            focusIndicator = null
        }
    }

    LaunchedEffect(shutterFlash) {
        if (shutterFlash) {
            delay(110)
            shutterFlash = false
        }
    }

    DisposableEffect(lifecycleOwner) {
        controller.start(lifecycleOwner, glPreview.surfaceProvider(ContextCompat.getMainExecutor(context)))
        onDispose {
            glPreview.release()
        }
    }

    BoxWithConstraints(
        modifier = Modifier
            .fillMaxSize()
            .background(GSTheme.ObsidianCanvas)
    ) {
        val isLandscape = maxWidth > maxHeight
        val wPx = with(density) { maxWidth.toPx() }
        val hPx = with(density) { maxHeight.toPx() }

        LaunchedEffect(wPx, hPx) {
            @Suppress("DEPRECATION")
            val rot = context.display?.rotation ?: 0
            controller.updateViewportSize(wPx, hPx, rot)
        }

        // 1. 底层 OpenGL ES 3.0 实时 65³ 3D LUT 相机预览
        AndroidView(
            factory = { glPreview },
            modifier = Modifier
                .fillMaxSize()
                .pointerInput(wPx, hPx) {
                    detectTapGestures(
                        onTap = { pos ->
                            focusIndicator = pos
                            controller.tapToFocus(pos.x / wPx.coerceAtLeast(1f), pos.y / hPx.coerceAtLeast(1f))
                        },
                        onDoubleTap = { pos ->
                            focusIndicator = pos
                            controller.doubleTapLockTarget(pos.x / wPx.coerceAtLeast(1f), pos.y / hPx.coerceAtLeast(1f))
                        }
                    )
                }
                .pointerInput(Unit) {
                    detectTransformGestures { _, _, zoomChange, _ ->
                        if (zoomChange != 1f) {
                            controller.setZoom(controller.zoomRatio.value * zoomChange)
                        }
                    }
                }
        )

        // 1a. 手持流光慢门实时渐进预览层
        longExpPreview?.let { previewBmp ->
            Image(
                bitmap = previewBmp.asImageBitmap(),
                contentDescription = "Long Exposure Preview",
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize()
            )
        }

        // 1b. PRO 对焦峰值 & 高光过曝斑马纹叠加层
        proAssistOverlay?.let { assistBmp ->
            Image(
                bitmap = assistBmp.asImageBitmap(),
                contentDescription = "PRO Assist",
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize()
            )
        }

        // 2. 单 Pass GPU Canvas 引导与 1:1 遮幅层
        ViewfinderOverlay(
            feedback = feedback,
            aspectRatioMode = aspectRatio,
            isAIEnabled = isAIEnabled,
            focusPoint = focusIndicator
        )

        // 2b. 智能 HDR / 慢门 / AI 优选连拍实时进度居中胶囊
        if (captureProgress != null) {
            Text(
                text = captureProgress ?: "",
                color = GSTheme.LakeMist,
                fontSize = 13.sp,
                fontFamily = FontFamily.Monospace,
                fontWeight = FontWeight.Bold,
                modifier = Modifier
                    .align(Alignment.Center)
                    .background(GSTheme.SmokedGlassBase.copy(alpha = 0.88f), RoundedCornerShape(50))
                    .border(0.8.dp, GSTheme.LakeMist.copy(alpha = 0.55f), RoundedCornerShape(50))
                    .padding(horizontal = 16.dp, vertical = 8.dp)
            )
        }

        // 3. 快门暗闪反馈
        if (shutterFlash) {
            Box(modifier = Modifier.fillMaxSize().background(Color.Black.copy(alpha = 0.55f)))
        }

        // 4. 自适应控制台（横屏电影监视器 vs 竖屏经典布局）
        if (isLandscape) {
            LandscapeCinemaHUD(
                controller = controller,
                feedback = feedback,
                aspectLabel = aspectRatio.label,
                flashState = flashState,
                isZenMode = isZenMode,
                showProDrawer = showProDrawer,
                showPrecisionDial = showPrecisionDial,
                dialParamIdx = dialParamIdx,
                onSelectDialParam = { dialParamIdx = it },
                onTogglePrecisionDial = { showPrecisionDial = !showPrecisionDial },
                isOrientationLocked = isOrientationLocked,
                onToggleOrientationLock = {
                    isOrientationLocked = !isOrientationLocked
                    activity?.requestedOrientation = if (isOrientationLocked) {
                        ActivityInfo.SCREEN_ORIENTATION_LOCKED
                    } else {
                        ActivityInfo.SCREEN_ORIENTATION_SENSOR
                    }
                    controller.showToast(if (isOrientationLocked) "已锁定当前横屏方向" else "已恢复重力自由横竖屏")
                },
                isAIEnabled = isAIEnabled,
                selectedTemplateName = selectedTemplate?.name,
                shootingMode = shootingMode,
                zoomRatio = zoomRatio,
                minZoom = minZoom,
                maxZoom = maxZoom,
                isCapturing = isCapturing,
                lastPhotoPath = filmRoll.firstOrNull()?.filePath,
                toastMsg = toastMsg,
                onTogglePro = { showProDrawer = !showProDrawer },
                onOpenStyles = { showStyleLibrary = true },
                onOpenRoll = { showFilmRoll = true },
                onOpenSettings = { showSettings = true },
                onCapture = { controller.capturePhoto { shutterFlash = true } }
            )
        } else {
            PortraitStandardHUD(
                controller = controller,
                feedback = feedback,
                aspectRatio = aspectRatio,
                flashState = flashState,
                isZenMode = isZenMode,
                showProDrawer = showProDrawer,
                showPrecisionDial = showPrecisionDial,
                dialParamIdx = dialParamIdx,
                onSelectDialParam = { dialParamIdx = it },
                onTogglePrecisionDial = { showPrecisionDial = !showPrecisionDial },
                onForceLandscape = {
                    activity?.requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
                    isOrientationLocked = false
                },
                isLightTrailMode = isLightTrailMode,
                isAIEnabled = isAIEnabled,
                selectedTemplate = selectedTemplate,
                showChecklist = showChecklist,
                onToggleChecklist = { showChecklist = !showChecklist },
                shootingMode = shootingMode,
                aperturePreset = aperturePreset,
                selectedLutId = selectedLutId,
                zoomRatio = zoomRatio,
                minZoom = minZoom,
                maxZoom = maxZoom,
                isCapturing = isCapturing,
                lastPhotoPath = filmRoll.firstOrNull()?.filePath,
                toastMsg = toastMsg,
                thermalBadge = if (thermalPolicy.isThrottled) thermalPolicy.throttleBadge else null,
                telemetryText = "${telemetry.focalMM}mm · ISO ${telemetry.iso} · ${telemetry.shutterLabel}",
                onTogglePro = { showProDrawer = !showProDrawer },
                onOpenStyles = { showStyleLibrary = true },
                onOpenRoll = { showFilmRoll = true },
                onOpenSettings = { showSettings = true },
                onCapture = { controller.capturePhoto { shutterFlash = true } }
            )
        }

        // 5. 全屏弹窗层（风格模板库 / 胶卷暗房 / 设置）
        if (showStyleLibrary) {
            StyleLibraryOverlay(controller = controller, onDismiss = { showStyleLibrary = false })
        }
        if (showFilmRoll) {
            FilmRollAndDarkroomOverlay(controller = controller, onDismiss = { showFilmRoll = false })
        }
        if (showSettings) {
            SettingsOverlay(controller = controller, onDismiss = { showSettings = false })
        }
    }
}

@Composable
private fun PortraitStandardHUD(
    controller: GSCameraController,
    feedback: com.gs.guanzhen.core.CompositionFeedback,
    aspectRatio: AspectRatioMode,
    flashState: FlashState,
    isZenMode: Boolean,
    showProDrawer: Boolean,
    showPrecisionDial: Boolean,
    dialParamIdx: Int,
    onSelectDialParam: (Int) -> Unit,
    onTogglePrecisionDial: () -> Unit,
    onForceLandscape: () -> Unit,
    isLightTrailMode: Boolean,
    isAIEnabled: Boolean,
    selectedTemplate: com.gs.guanzhen.core.ShootingTemplate?,
    showChecklist: Boolean,
    onToggleChecklist: () -> Unit,
    shootingMode: ShootingMode,
    aperturePreset: AperturePreset,
    selectedLutId: String?,
    zoomRatio: Float,
    minZoom: Float,
    maxZoom: Float,
    isCapturing: Boolean,
    lastPhotoPath: String?,
    toastMsg: String?,
    thermalBadge: String?,
    telemetryText: String,
    onTogglePro: () -> Unit,
    onOpenStyles: () -> Unit,
    onOpenRoll: () -> Unit,
    onOpenSettings: () -> Unit,
    onCapture: () -> Unit
) {
    val aspectLabel = aspectRatio.label
    Column(
        modifier = Modifier
            .fillMaxSize()
            .safeDrawingPadding()
            .padding(horizontal = 12.dp, vertical = 8.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        // 顶部三浮岛（零截断紧凑排布）
        Row(
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier.fillMaxWidth()
        ) {
            // 左浮岛：设置 | 闪光 | 画幅 | 纯净
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier
                    .clip(RoundedCornerShape(50))
                    .background(GSTheme.SmokedGlassBase.copy(alpha = 0.72f))
                    .border(0.7.dp, Color.White.copy(alpha = 0.18f), RoundedCornerShape(50))
                    .padding(horizontal = 6.dp, vertical = 5.dp)
            ) {
                Icon(
                    Icons.Rounded.Settings, "Settings", tint = Color.White,
                    modifier = Modifier.size(18.dp).clickable(onClick = onOpenSettings)
                )
                Spacer(Modifier.width(8.dp))
                val flashIcon = when (flashState) {
                    FlashState.ON -> Icons.Rounded.FlashOn
                    FlashState.OFF -> Icons.Rounded.FlashOff
                    FlashState.AUTO -> Icons.Rounded.FlashAuto
                }
                Icon(
                    flashIcon, "Flash",
                    tint = if (flashState == FlashState.ON) GSTheme.LakeMist else Color.White,
                    modifier = Modifier.size(18.dp).clickable { controller.cycleFlash() }
                )
                Spacer(Modifier.width(8.dp))
                Text(
                    text = aspectLabel,
                    color = if (aspectLabel == "4:3") Color.White else GSTheme.LakeMist,
                    fontSize = 11.sp,
                    fontFamily = FontFamily.Monospace,
                    fontWeight = FontWeight.Bold,
                    maxLines = 1,
                    modifier = Modifier.clickable { controller.cycleAspectRatio() }
                )
                Spacer(Modifier.width(8.dp))
                Icon(
                    if (isZenMode) Icons.Rounded.VisibilityOff else Icons.Rounded.Visibility,
                    "Zen",
                    tint = if (isZenMode) GSTheme.LakeMist else Color.White,
                    modifier = Modifier.size(17.dp).clickable { controller.toggleZenMode() }
                )
            }

            Spacer(Modifier.weight(1f))

            // 中央风格模板入口
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier
                    .clip(RoundedCornerShape(50))
                    .background(GSTheme.SmokedGlassBase.copy(alpha = 0.76f))
                    .border(0.7.dp, if (selectedTemplate != null) GSTheme.LakePrimary else Color.White.copy(alpha = 0.2f), RoundedCornerShape(50))
                    .clickable(onClick = onOpenStyles)
                    .padding(horizontal = 10.dp, vertical = 5.dp)
            ) {
                Box(modifier = Modifier.size(6.dp).background(GSTheme.LakeMist, CircleShape))
                Spacer(Modifier.width(5.dp))
                Text(
                    text = selectedTemplate?.name ?: "风格模板",
                    color = Color.White,
                    fontSize = 11.5.sp,
                    fontWeight = FontWeight.SemiBold,
                    maxLines = 1
                )
                Icon(Icons.Rounded.KeyboardArrowDown, null, tint = GSTheme.LakeMist, modifier = Modifier.size(15.dp))
            }

            Spacer(Modifier.weight(1f))

            // 右浮岛：PRO | AI
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier
                    .clip(RoundedCornerShape(50))
                    .background(GSTheme.SmokedGlassBase.copy(alpha = 0.72f))
                    .border(0.7.dp, Color.White.copy(alpha = 0.18f), RoundedCornerShape(50))
                    .padding(horizontal = 4.dp, vertical = 3.dp)
            ) {
                Text(
                    text = "PRO",
                    color = if (showProDrawer) GSTheme.DeepInk else GSTheme.LakeMist,
                    fontSize = 10.sp,
                    fontFamily = FontFamily.Monospace,
                    fontWeight = FontWeight.Bold,
                    modifier = Modifier
                        .clip(RoundedCornerShape(50))
                        .background(if (showProDrawer) GSTheme.LakePrimary else Color.Transparent)
                        .clickable(onClick = onTogglePro)
                        .padding(horizontal = 7.dp, vertical = 3.dp)
                )
                Spacer(Modifier.width(3.dp))
                Text(
                    text = "AI",
                    color = if (isAIEnabled) GSTheme.DeepInk else Color.White.copy(alpha = 0.55f),
                    fontSize = 10.sp,
                    fontWeight = FontWeight.Bold,
                    modifier = Modifier
                        .clip(RoundedCornerShape(50))
                        .background(if (isAIEnabled) GSTheme.LakePrimary else Color.Transparent)
                        .clickable { controller.toggleAI() }
                        .padding(horizontal = 7.dp, vertical = 3.dp)
                )
            }
        }

        if (thermalBadge != null) {
            Spacer(Modifier.height(6.dp))
            Text(
                text = thermalBadge,
                color = GSTheme.WarmAmber,
                fontSize = 10.sp,
                fontWeight = FontWeight.SemiBold,
                modifier = Modifier
                    .background(Color.Black.copy(alpha = 0.56f), RoundedCornerShape(50))
                    .padding(horizontal = 10.dp, vertical = 3.dp)
            )
        }

        // AI 导演胶囊 + 模板三步指引清单
        if (!isZenMode && isAIEnabled) {
            Spacer(Modifier.height(8.dp))
            val accent = if (feedback.isOptimal) GSTheme.LakeMist else GSTheme.LakePrimary
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier
                    .clip(RoundedCornerShape(50))
                    .background(GSTheme.SmokedGlassBase.copy(alpha = 0.76f))
                    .border(0.7.dp, accent.copy(alpha = 0.45f), RoundedCornerShape(50))
                    .padding(horizontal = 10.dp, vertical = 5.dp)
            ) {
                Text(
                    text = feedback.activeTemplate.name,
                    color = accent,
                    fontSize = 11.sp,
                    fontWeight = FontWeight.Bold,
                    modifier = Modifier
                        .background(accent.copy(alpha = 0.16f), RoundedCornerShape(50))
                        .clickable(onClick = onOpenStyles)
                        .padding(horizontal = 7.dp, vertical = 2.dp)
                )
                Spacer(Modifier.width(7.dp))
                Text(
                    text = feedback.primaryHint,
                    color = Color.White.copy(alpha = 0.94f),
                    fontSize = 11.5.sp,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f, fill = false)
                )
                if (selectedTemplate != null) {
                    Spacer(Modifier.width(6.dp))
                    Icon(
                        Icons.Rounded.List, "Checklist", tint = GSTheme.LakeMist,
                        modifier = Modifier.size(16.dp).clickable(onClick = onToggleChecklist)
                    )
                    Spacer(Modifier.width(4.dp))
                    Icon(
                        Icons.Rounded.Close, "Exit Template", tint = Color.White.copy(alpha = 0.7f),
                        modifier = Modifier.size(15.dp).clickable { controller.selectTemplate(null) }
                    )
                }
                Spacer(Modifier.width(6.dp))
                Text(
                    text = "${feedback.score}",
                    color = accent,
                    fontSize = 11.sp,
                    fontFamily = FontFamily.Monospace,
                    fontWeight = FontWeight.Bold
                )
            }

            if (selectedTemplate != null && showChecklist) {
                val posDone = feedback.horizon.isLevel || feedback.horizon.isTopDown
                val lightDone = feedback.score >= 70
                val frameDone = feedback.isOptimal || feedback.score >= 82
                val doneCount = (if (posDone) 1 else 0) + (if (lightDone) 1 else 0) + (if (frameDone) 1 else 0)
                Spacer(Modifier.height(6.dp))
                Column(
                    verticalArrangement = Arrangement.spacedBy(4.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(14.dp))
                        .background(GSTheme.SmokedGlassBase.copy(alpha = 0.88f))
                        .border(0.7.dp, if (doneCount == 3) GSTheme.LakeMist else GSTheme.LakeMist.copy(alpha = 0.28f), RoundedCornerShape(14.dp))
                        .padding(10.dp)
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(selectedTemplate.name, color = GSTheme.LakeMist, fontSize = 11.5.sp, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                        Text(
                            text = if (doneCount == 3) "3/3 完美成片" else "$doneCount/3 通关",
                            color = if (doneCount == 3) GSTheme.DeepInk else GSTheme.LakeMist,
                            fontSize = 9.5.sp,
                            fontFamily = FontFamily.Monospace,
                            fontWeight = FontWeight.Bold,
                            modifier = Modifier
                                .clip(RoundedCornerShape(50))
                                .background(if (doneCount == 3) GSTheme.LakePrimary else GSTheme.LakePrimary.copy(alpha = 0.20f))
                                .padding(horizontal = 7.dp, vertical = 2.dp)
                        )
                    }
                    Text("${if (posDone) "✓" else "○"} 机位：${selectedTemplate.cameraPositionTip}", color = if (posDone) GSTheme.LakeMist else Color.White.copy(alpha = 0.86f), fontSize = 11.sp)
                    Text("${if (lightDone) "✓" else "○"} 光线：${selectedTemplate.lightingTip}", color = if (lightDone) GSTheme.LakeMist else Color.White.copy(alpha = 0.86f), fontSize = 11.sp)
                    Text("${if (frameDone) "✓" else "○"} 构图：${selectedTemplate.framingTip}", color = if (frameDone) GSTheme.LakeMist else Color.White.copy(alpha = 0.86f), fontSize = 11.sp)
                }
            }

            Spacer(Modifier.height(4.dp))
            Text(
                text = telemetryText,
                color = Color.White.copy(alpha = 0.65f),
                fontSize = 10.sp,
                fontFamily = FontFamily.Monospace
            )
        }

        Spacer(Modifier.weight(1f))

        if (toastMsg != null) {
            Text(
                text = toastMsg,
                color = Color.White,
                fontSize = 12.sp,
                fontWeight = FontWeight.SemiBold,
                modifier = Modifier
                    .background(GSTheme.SmokedGlassBase.copy(alpha = 0.88f), RoundedCornerShape(50))
                    .border(0.7.dp, GSTheme.LakePrimary.copy(alpha = 0.5f), RoundedCornerShape(50))
                    .padding(horizontal = 14.dp, vertical = 6.dp)
            )
            Spacer(Modifier.height(8.dp))
        }

        if (showProDrawer && !isZenMode) {
            ProManualAndLutDrawer(controller = controller)
            Spacer(Modifier.height(8.dp))
        }

        // 大光圈档位快捷条
        if (!showProDrawer && !isZenMode && shootingMode == ShootingMode.APERTURE) {
            Row(
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                modifier = Modifier
                    .clip(RoundedCornerShape(50))
                    .background(GSTheme.SmokedGlassBase.copy(alpha = 0.72f))
                    .padding(horizontal = 8.dp, vertical = 4.dp)
            ) {
                AperturePreset.entries.forEach { ap ->
                    val sel = ap == aperturePreset
                    Text(
                        text = ap.label,
                        color = if (sel) GSTheme.DeepInk else Color.White.copy(alpha = 0.82f),
                        fontSize = 10.5.sp,
                        fontFamily = FontFamily.Monospace,
                        fontWeight = FontWeight.Bold,
                        modifier = Modifier
                            .clip(RoundedCornerShape(50))
                            .background(if (sel) GSTheme.LakePrimary else Color.Transparent)
                            .clickable { controller.setAperturePreset(ap) }
                            .padding(horizontal = 7.dp, vertical = 2.dp)
                    )
                }
            }
            Spacer(Modifier.height(6.dp))
        }

        // 竖屏选 65:24 / 2.39:1 超宽画幅时悬浮「一键横屏」微胶囊
        if (!showProDrawer && !isZenMode && (aspectRatio == AspectRatioMode.XPAN_65X24 || aspectRatio == AspectRatioMode.CINEMA_239)) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier
                    .clip(RoundedCornerShape(50))
                    .background(GSTheme.SmokedGlassBase.copy(alpha = 0.84f))
                    .border(0.7.dp, GSTheme.LakeMist.copy(alpha = 0.45f), RoundedCornerShape(50))
                    .clickable(onClick = onForceLandscape)
                    .padding(horizontal = 12.dp, vertical = 5.dp)
            ) {
                Icon(Icons.Rounded.ScreenRotation, "Landscape", tint = GSTheme.LakeMist, modifier = Modifier.size(13.dp))
                Spacer(Modifier.width(6.dp))
                Text("点此一键横屏 · 展开全宽电影画幅", color = Color.White, fontSize = 11.sp, fontWeight = FontWeight.SemiBold)
            }
            Spacer(Modifier.height(6.dp))
        }

        // 慢门风格快捷切换（丝绢流水 vs 车轨流光）
        if (!showProDrawer && !isZenMode && shootingMode == ShootingMode.LONG_EXPOSURE) {
            Row(
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                modifier = Modifier
                    .clip(RoundedCornerShape(50))
                    .background(GSTheme.SmokedGlassBase.copy(alpha = 0.72f))
                    .padding(horizontal = 8.dp, vertical = 4.dp)
            ) {
                listOf(false to "丝绢流水", true to "车轨流光").forEach { (trail, title) ->
                    val sel = isLightTrailMode == trail
                    Text(
                        text = title,
                        color = if (sel) GSTheme.DeepInk else Color.White.copy(alpha = 0.82f),
                        fontSize = 10.5.sp,
                        fontWeight = FontWeight.Bold,
                        modifier = Modifier
                            .clip(RoundedCornerShape(50))
                            .background(if (sel) GSTheme.LakePrimary else Color.Transparent)
                            .clickable { if (isLightTrailMode != trail) controller.toggleLightTrailMode() }
                            .padding(horizontal = 9.dp, vertical = 2.dp)
                    )
                }
            }
            Spacer(Modifier.height(6.dp))
        }

        // 精密触觉滚轮（EV / ZOOM / LUT 三模）
        if (showPrecisionDial && !showProDrawer && !isZenMode) {
            AndroidPrecisionDial(
                controller = controller,
                activeParam = dialParamIdx,
                onSelectParam = onSelectDialParam,
                modifier = Modifier.fillMaxWidth(0.92f)
            )
            Spacer(Modifier.height(6.dp))
        }

        // 焦段切换胶囊 + 精密滚轮开关
        if (!isZenMode) {
            val presets = remember(minZoom, maxZoom) {
                buildList {
                    if (minZoom <= 0.65f) add(0.5f)
                    add(1.0f)
                    if (maxZoom >= 2.0f) add(2.0f)
                    if (maxZoom >= 5.0f) add(5.0f)
                }
            }
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Row(
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    modifier = Modifier
                        .clip(RoundedCornerShape(50))
                        .background(GSTheme.SmokedGlassBase.copy(alpha = 0.72f))
                        .border(0.6.dp, Color.White.copy(alpha = 0.16f), RoundedCornerShape(50))
                        .padding(horizontal = 6.dp, vertical = 4.dp)
                ) {
                    presets.forEach { z ->
                        val sel = kotlin.math.abs(zoomRatio - z) < 0.18f
                        Text(
                            text = if (z < 1f) "0.5" else "${z.toInt()}x",
                            color = if (sel) GSTheme.DeepInk else Color.White.copy(alpha = 0.85f),
                            fontSize = 11.sp,
                            fontFamily = FontFamily.Monospace,
                            fontWeight = FontWeight.Bold,
                            modifier = Modifier
                                .clip(RoundedCornerShape(50))
                                .background(if (sel) GSTheme.LakePrimary else Color.Transparent)
                                .clickable { controller.setZoom(z) }
                                .padding(horizontal = 9.dp, vertical = 3.dp)
                        )
                    }
                }
                Box(
                    contentAlignment = Alignment.Center,
                    modifier = Modifier
                        .size(30.dp)
                        .clip(CircleShape)
                        .background(if (showPrecisionDial) GSTheme.LakePrimary else GSTheme.SmokedGlassBase.copy(alpha = 0.74f))
                        .border(0.6.dp, GSTheme.LakeMist.copy(alpha = 0.35f), CircleShape)
                        .clickable(onClick = onTogglePrecisionDial)
                ) {
                    Icon(Icons.Rounded.Tune, "Dial", tint = if (showPrecisionDial) GSTheme.DeepInk else GSTheme.LakeMist, modifier = Modifier.size(16.dp))
                }
            }

            Spacer(Modifier.height(8.dp))

            // 快捷胶片 LUT 横向滑动条
            Row(
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                modifier = Modifier
                    .fillMaxWidth()
                    .horizontalScroll(rememberScrollState())
            ) {
                FilmLUTCatalog.allLUTs.take(12).forEach { lut ->
                    val sel = (selectedLutId ?: FilmLUTCatalog.NATURAL_ID) == lut.id
                    Text(
                        text = lut.name,
                        color = if (sel) GSTheme.DeepInk else Color.White.copy(alpha = 0.84f),
                        fontSize = 11.sp,
                        fontWeight = if (sel) FontWeight.Bold else FontWeight.Medium,
                        modifier = Modifier
                            .clip(RoundedCornerShape(50))
                            .background(if (sel) GSTheme.LakePrimary else GSTheme.SmokedGlassBase.copy(alpha = 0.72f))
                            .clickable { controller.setLut(lut.id) }
                            .padding(horizontal = 10.dp, vertical = 4.dp)
                    )
                }
            }

            Spacer(Modifier.height(8.dp))

            // 五大拍摄模式切换条
            Row(
                horizontalArrangement = Arrangement.spacedBy(16.dp),
                modifier = Modifier.horizontalScroll(rememberScrollState())
            ) {
                ShootingMode.entries.forEach { mode ->
                    val sel = mode == shootingMode
                    Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.clickable { controller.setShootingMode(mode) }) {
                        Text(
                            text = mode.titleZh,
                            color = if (sel) GSTheme.LakeMist else Color.White.copy(alpha = 0.58f),
                            fontSize = 12.sp,
                            fontWeight = if (sel) FontWeight.Bold else FontWeight.Medium
                        )
                        Spacer(Modifier.height(3.dp))
                        Box(modifier = Modifier.size(4.dp).background(if (sel) GSTheme.LakeMist else Color.Transparent, CircleShape))
                    }
                }
            }
        }

        Spacer(Modifier.height(10.dp))

        // 底部严格对称快门栏
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween,
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 18.dp, vertical = 4.dp)
        ) {
            FilmRollThumb(photoPath = lastPhotoPath, onClick = onOpenRoll)
            ShutterButton(isOptimal = isAIEnabled && feedback.isOptimal, isCapturing = isCapturing, onClick = onCapture)
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .size(46.dp)
                    .clip(CircleShape)
                    .background(GSTheme.SmokedGlassBase.copy(alpha = 0.76f))
                    .border(0.8.dp, Color.White.copy(alpha = 0.22f), CircleShape)
                    .clickable { controller.flipCamera() }
            ) {
                Icon(Icons.Rounded.Cameraswitch, "Flip", tint = Color.White, modifier = Modifier.size(22.dp))
            }
        }
    }
}

/**
 * 横屏专业电影监视器左右分栏布局（左工具竖栏 · 中央超宽导演条与模式条 · 右拇指快门区）
 */
@Composable
private fun LandscapeCinemaHUD(
    controller: GSCameraController,
    feedback: com.gs.guanzhen.core.CompositionFeedback,
    aspectLabel: String,
    flashState: FlashState,
    isZenMode: Boolean,
    showProDrawer: Boolean,
    showPrecisionDial: Boolean,
    dialParamIdx: Int,
    onSelectDialParam: (Int) -> Unit,
    onTogglePrecisionDial: () -> Unit,
    isOrientationLocked: Boolean,
    onToggleOrientationLock: () -> Unit,
    isAIEnabled: Boolean,
    selectedTemplateName: String?,
    shootingMode: ShootingMode,
    zoomRatio: Float,
    minZoom: Float,
    maxZoom: Float,
    isCapturing: Boolean,
    lastPhotoPath: String?,
    toastMsg: String?,
    onTogglePro: () -> Unit,
    onOpenStyles: () -> Unit,
    onOpenRoll: () -> Unit,
    onOpenSettings: () -> Unit,
    onCapture: () -> Unit
) {
    Row(
        modifier = Modifier
            .fillMaxSize()
            .safeDrawingPadding()
            .padding(horizontal = 12.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        // 1. 左侧液态玻璃工具竖栏
        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(10.dp),
            modifier = Modifier
                .clip(RoundedCornerShape(24.dp))
                .background(GSTheme.SmokedGlassBase.copy(alpha = 0.76f))
                .border(0.7.dp, Color.White.copy(alpha = 0.18f), RoundedCornerShape(24.dp))
                .padding(horizontal = 8.dp, vertical = 12.dp)
        ) {
            Icon(Icons.Rounded.Settings, "Settings", tint = Color.White, modifier = Modifier.size(20.dp).clickable(onClick = onOpenSettings))
            val flashIcon = when (flashState) {
                FlashState.ON -> Icons.Rounded.FlashOn
                FlashState.OFF -> Icons.Rounded.FlashOff
                FlashState.AUTO -> Icons.Rounded.FlashAuto
            }
            Icon(flashIcon, "Flash", tint = if (flashState == FlashState.ON) GSTheme.LakeMist else Color.White, modifier = Modifier.size(20.dp).clickable { controller.cycleFlash() })
            Text(
                text = aspectLabel,
                color = if (aspectLabel == "4:3") Color.White else GSTheme.LakeMist,
                fontSize = 10.sp,
                fontFamily = FontFamily.Monospace,
                fontWeight = FontWeight.Bold,
                modifier = Modifier
                    .clip(RoundedCornerShape(50))
                    .background(Color.White.copy(alpha = 0.10f))
                    .clickable { controller.cycleAspectRatio() }
                    .padding(horizontal = 6.dp, vertical = 4.dp)
            )
            Icon(
                if (isOrientationLocked) Icons.Rounded.Lock else Icons.Rounded.ScreenRotation,
                "OrientationLock",
                tint = if (isOrientationLocked) GSTheme.LakeMist else Color.White,
                modifier = Modifier.size(18.dp).clickable(onClick = onToggleOrientationLock)
            )
            Icon(
                if (isZenMode) Icons.Rounded.VisibilityOff else Icons.Rounded.Visibility,
                "Zen",
                tint = if (isZenMode) GSTheme.LakeMist else Color.White,
                modifier = Modifier.size(19.dp).clickable { controller.toggleZenMode() }
            )
            Text(
                text = "PRO",
                color = if (showProDrawer) GSTheme.DeepInk else GSTheme.LakeMist,
                fontSize = 10.sp,
                fontFamily = FontFamily.Monospace,
                fontWeight = FontWeight.Bold,
                modifier = Modifier
                    .clip(RoundedCornerShape(50))
                    .background(if (showProDrawer) GSTheme.LakePrimary else Color.White.copy(alpha = 0.08f))
                    .clickable(onClick = onTogglePro)
                    .padding(horizontal = 8.dp, vertical = 4.dp)
            )
            Text(
                text = "AI",
                color = if (isAIEnabled) GSTheme.DeepInk else Color.White.copy(alpha = 0.55f),
                fontSize = 10.sp,
                fontWeight = FontWeight.Bold,
                modifier = Modifier
                    .clip(RoundedCornerShape(50))
                    .background(if (isAIEnabled) GSTheme.LakePrimary else Color.White.copy(alpha = 0.08f))
                    .clickable { controller.toggleAI() }
                    .padding(horizontal = 10.dp, vertical = 4.dp)
            )
        }

        // 2. 中央超宽视野（顶部模板+导演胶囊 / 底部焦段与模式快捷条）
        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            modifier = Modifier
                .weight(1f)
                .fillMaxHeight()
                .padding(horizontal = 12.dp)
        ) {
            if (!isZenMode) {
                Row(
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier
                            .clip(RoundedCornerShape(50))
                            .background(GSTheme.SmokedGlassBase.copy(alpha = 0.78f))
                            .border(0.7.dp, if (selectedTemplateName != null) GSTheme.LakePrimary else Color.White.copy(alpha = 0.2f), RoundedCornerShape(50))
                            .clickable(onClick = onOpenStyles)
                            .padding(horizontal = 12.dp, vertical = 5.dp)
                    ) {
                        Icon(Icons.Rounded.AutoAwesome, null, tint = GSTheme.LakeMist, modifier = Modifier.size(14.dp))
                        Spacer(Modifier.width(5.dp))
                        Text(selectedTemplateName ?: "风格模板", color = Color.White, fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold)
                    }

                    if (isAIEnabled) {
                        val accent = if (feedback.isOptimal) GSTheme.LakeMist else GSTheme.LakePrimary
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier
                                .clip(RoundedCornerShape(50))
                                .background(GSTheme.SmokedGlassBase.copy(alpha = 0.78f))
                                .border(0.7.dp, accent.copy(alpha = 0.45f), RoundedCornerShape(50))
                                .padding(horizontal = 12.dp, vertical = 5.dp)
                        ) {
                            Text(feedback.activeTemplate.name, color = accent, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                            Text(" · ${feedback.primaryHint}", color = Color.White.copy(alpha = 0.94f), fontSize = 11.5.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            Spacer(Modifier.width(8.dp))
                            Text("${feedback.score}", color = accent, fontSize = 11.sp, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Bold)
                        }
                    }
                }
            }

            Spacer(Modifier.weight(1f))

            if (toastMsg != null) {
                Text(
                    text = toastMsg,
                    color = Color.White,
                    fontSize = 11.5.sp,
                    modifier = Modifier
                        .background(GSTheme.SmokedGlassBase.copy(alpha = 0.88f), RoundedCornerShape(50))
                        .padding(horizontal = 12.dp, vertical = 5.dp)
                )
                Spacer(Modifier.height(6.dp))
            }

            if (showPrecisionDial && !showProDrawer && !isZenMode) {
                AndroidPrecisionDial(
                    controller = controller,
                    activeParam = dialParamIdx,
                    onSelectParam = onSelectDialParam,
                    modifier = Modifier.fillMaxWidth(0.76f)
                )
                Spacer(Modifier.height(6.dp))
            }

            if (showProDrawer && !isZenMode) {
                ProManualAndLutDrawer(controller = controller, modifier = Modifier.fillMaxWidth(0.86f))
            } else if (!isZenMode) {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                    val presets = buildList {
                        if (minZoom <= 0.65f) add(0.5f)
                        add(1.0f)
                        if (maxZoom >= 2.0f) add(2.0f)
                        if (maxZoom >= 5.0f) add(5.0f)
                    }
                    Row(
                        horizontalArrangement = Arrangement.spacedBy(4.dp),
                        modifier = Modifier
                            .clip(RoundedCornerShape(50))
                            .background(GSTheme.SmokedGlassBase.copy(alpha = 0.72f))
                            .padding(horizontal = 6.dp, vertical = 4.dp)
                    ) {
                        presets.forEach { z ->
                            val sel = kotlin.math.abs(zoomRatio - z) < 0.18f
                            Text(
                                text = if (z < 1f) "0.5" else "${z.toInt()}x",
                                color = if (sel) GSTheme.DeepInk else Color.White.copy(alpha = 0.85f),
                                fontSize = 10.5.sp,
                                fontFamily = FontFamily.Monospace,
                                fontWeight = FontWeight.Bold,
                                modifier = Modifier
                                    .clip(RoundedCornerShape(50))
                                    .background(if (sel) GSTheme.LakePrimary else Color.Transparent)
                                    .clickable { controller.setZoom(z) }
                                    .padding(horizontal = 7.dp, vertical = 2.dp)
                            )
                        }
                    }

                    Box(
                        contentAlignment = Alignment.Center,
                        modifier = Modifier
                            .size(28.dp)
                            .clip(CircleShape)
                            .background(if (showPrecisionDial) GSTheme.LakePrimary else GSTheme.SmokedGlassBase.copy(alpha = 0.74f))
                            .border(0.6.dp, GSTheme.LakeMist.copy(alpha = 0.35f), CircleShape)
                            .clickable(onClick = onTogglePrecisionDial)
                    ) {
                        Icon(Icons.Rounded.Tune, "Dial", tint = if (showPrecisionDial) GSTheme.DeepInk else GSTheme.LakeMist, modifier = Modifier.size(15.dp))
                    }

                    Row(
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                        modifier = Modifier
                            .clip(RoundedCornerShape(50))
                            .background(GSTheme.SmokedGlassBase.copy(alpha = 0.72f))
                            .padding(horizontal = 12.dp, vertical = 5.dp)
                    ) {
                        ShootingMode.entries.forEach { mode ->
                            val sel = mode == shootingMode
                            Text(
                                text = mode.titleZh,
                                color = if (sel) GSTheme.LakeMist else Color.White.copy(alpha = 0.62f),
                                fontSize = 11.sp,
                                fontWeight = if (sel) FontWeight.Bold else FontWeight.Medium,
                                modifier = Modifier.clickable { controller.setShootingMode(mode) }
                            )
                        }
                    }
                }
            }
        }

        // 3. 右侧拇指快门竖栏
        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.SpaceEvenly,
            modifier = Modifier
                .width(88.dp)
                .fillMaxHeight()
        ) {
            Box(
                contentAlignment = Alignment.Center,
                modifier = Modifier
                    .size(42.dp)
                    .clip(CircleShape)
                    .background(GSTheme.SmokedGlassBase.copy(alpha = 0.76f))
                    .border(0.8.dp, Color.White.copy(alpha = 0.22f), CircleShape)
                    .clickable { controller.flipCamera() }
            ) {
                Icon(Icons.Rounded.Cameraswitch, "Flip", tint = Color.White, modifier = Modifier.size(20.dp))
            }

            ShutterButton(isOptimal = isAIEnabled && feedback.isOptimal, isCapturing = isCapturing, onClick = onCapture)

            FilmRollThumb(photoPath = lastPhotoPath, onClick = onOpenRoll)
        }
    }
}

@Composable
private fun ShutterButton(isOptimal: Boolean, isCapturing: Boolean, onClick: () -> Unit) {
    val ringColor = if (isOptimal) GSTheme.LakeMist else Color.White.copy(alpha = 0.90f)
    Box(
        contentAlignment = Alignment.Center,
        modifier = Modifier
            .size(72.dp)
            .clip(CircleShape)
            .border(3.dp, ringColor, CircleShape)
            .clickable(enabled = !isCapturing, onClick = onClick)
            .padding(6.dp)
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .clip(CircleShape)
                .background(if (isCapturing) GSTheme.LakePrimary else Color.White)
        )
    }
}

@Composable
private fun FilmRollThumb(photoPath: String?, onClick: () -> Unit) {
    Box(
        contentAlignment = Alignment.Center,
        modifier = Modifier
            .size(48.dp)
            .clip(RoundedCornerShape(13.dp))
            .background(GSTheme.SmokedGlassBase.copy(alpha = 0.80f))
            .border(0.8.dp, if (photoPath != null) GSTheme.LakeMist.copy(alpha = 0.6f) else Color.White.copy(alpha = 0.22f), RoundedCornerShape(13.dp))
            .clickable(onClick = onClick)
    ) {
        val bmp = remember(photoPath) { photoPath?.let { BitmapFactory.decodeFile(it) } }
        if (bmp != null) {
            Image(
                bitmap = bmp.asImageBitmap(),
                contentDescription = "Film Roll",
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize()
            )
        } else {
            Icon(Icons.Rounded.PhotoLibrary, "Film Roll", tint = GSTheme.LakeMist, modifier = Modifier.size(22.dp))
        }
    }
}

/**
 * v9.0 电影监视器精密触觉滚轮（EV 曝光 / 光学变焦 / 65³ LUT 强度三模直调 + 刻度表冠触觉阻尼）
 */
@Composable
private fun AndroidPrecisionDial(
    controller: GSCameraController,
    activeParam: Int,
    onSelectParam: (Int) -> Unit,
    modifier: Modifier = Modifier
) {
    val ev by controller.exposureBias.collectAsState()
    val zoom by controller.zoomRatio.collectAsState()
    val minZoom by controller.minZoom.collectAsState()
    val maxZoom by controller.maxZoom.collectAsState()
    val optics by controller.optics.collectAsState()
    val haptic = LocalHapticFeedback.current

    val labels = listOf("EV", "ZOOM", "LUT")
    val rangeMin = when (activeParam) {
        0 -> -2.0f
        1 -> minZoom
        else -> 0f
    }
    val rangeMax = when (activeParam) {
        0 -> 2.0f
        1 -> maxZoom.coerceAtLeast(2.0f)
        else -> 1f
    }
    val currentVal = when (activeParam) {
        0 -> ev
        1 -> zoom
        else -> optics.lutIntensity
    }
    val norm = ((currentVal - rangeMin) / (rangeMax - rangeMin).coerceAtLeast(0.01f)).coerceIn(0f, 1f)
    val valueText = when (activeParam) {
        0 -> String.format("%+.1f EV", ev)
        1 -> String.format("%.1fx", zoom)
        else -> "${(optics.lutIntensity * 100f).roundToInt()}%"
    }

    var lastTick by remember(activeParam) { mutableIntStateOf((norm * 36f).roundToInt()) }

    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        modifier = modifier
            .clip(RoundedCornerShape(50))
            .background(GSTheme.SmokedGlassBase.copy(alpha = 0.84f))
            .border(0.7.dp, GSTheme.LakeMist.copy(alpha = 0.30f), RoundedCornerShape(50))
            .padding(horizontal = 10.dp, vertical = 5.dp)
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(3.dp)) {
            labels.forEachIndexed { idx, title ->
                val sel = idx == activeParam
                Text(
                    text = title,
                    color = if (sel) GSTheme.DeepInk else Color.White.copy(alpha = 0.68f),
                    fontSize = 9.5.sp,
                    fontFamily = FontFamily.Monospace,
                    fontWeight = FontWeight.Bold,
                    modifier = Modifier
                        .clip(RoundedCornerShape(50))
                        .background(if (sel) GSTheme.LakePrimary else Color.White.copy(alpha = 0.08f))
                        .clickable { onSelectParam(idx) }
                        .padding(horizontal = 6.dp, vertical = 3.dp)
                )
            }
        }

        Canvas(
            modifier = Modifier
                .weight(1f)
                .height(24.dp)
                .pointerInput(activeParam, rangeMin, rangeMax) {
                    detectHorizontalDragGestures { _, dragAmount ->
                        val span = rangeMax - rangeMin
                        val delta = (dragAmount / size.width.toFloat().coerceAtLeast(80f)) * span * 1.15f
                        val cur = when (activeParam) {
                            0 -> controller.exposureBias.value
                            1 -> controller.zoomRatio.value
                            else -> controller.optics.value.lutIntensity
                        }
                        val next = (cur + delta).coerceIn(rangeMin, rangeMax)
                        val tick = (((next - rangeMin) / span.coerceAtLeast(0.01f)) * 36f).roundToInt()
                        if (tick != lastTick) {
                            lastTick = tick
                            haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        }
                        when (activeParam) {
                            0 -> controller.setExposureBias((next * 10f).roundToInt() / 10f)
                            1 -> controller.setZoom((next * 10f).roundToInt() / 10f)
                            else -> controller.updateOptics(controller.optics.value.copy(lutIntensity = next))
                        }
                    }
                }
        ) {
            val cy = size.height * 0.5f
            val cx = size.width * 0.5f
            val offsetPx = (0.5f - norm) * (size.width * 0.8f)
            val count = 27
            for (i in 0 until count) {
                val frac = i.toFloat() / (count - 1).coerceAtLeast(1)
                val x = frac * size.width * 0.85f + size.width * 0.075f + offsetPx * 0.55f
                if (x < 4f || x > size.width - 4f) continue
                val fade = (1f - (abs(x - cx) / (size.width * 0.5f)) * 0.9f).coerceAtLeast(0.14f)
                val major = i % 5 == 0
                val tickH = if (major) 12.dp.toPx() else 6.5.dp.toPx()
                drawLine(
                    color = Color.White.copy(alpha = (if (major) 0.85f else 0.42f) * fade),
                    start = Offset(x, cy - tickH * 0.5f),
                    end = Offset(x, cy + tickH * 0.5f),
                    strokeWidth = if (major) 1.4.dp.toPx() else 0.9.dp.toPx(),
                    cap = StrokeCap.Round
                )
            }
            drawLine(
                color = GSTheme.LakeMist,
                start = Offset(cx, 2.dp.toPx()),
                end = Offset(cx, size.height - 2.dp.toPx()),
                strokeWidth = 2.dp.toPx(),
                cap = StrokeCap.Round
            )
        }

        Text(
            text = valueText,
            color = GSTheme.LakeMist,
            fontSize = 10.sp,
            fontFamily = FontFamily.Monospace,
            fontWeight = FontWeight.Bold
        )
    }
}
