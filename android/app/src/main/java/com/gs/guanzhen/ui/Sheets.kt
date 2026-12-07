package com.gs.guanzhen.ui

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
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
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.ArrowBack
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.gs.guanzhen.camera.GSCameraController
import com.gs.guanzhen.core.AperturePreset
import com.gs.guanzhen.core.AspectRatioMode
import com.gs.guanzhen.core.CapturedPhotoItem
import kotlin.math.roundToInt
import com.gs.guanzhen.core.FilmLUTCatalog
import com.gs.guanzhen.core.GSTheme
import com.gs.guanzhen.core.PerformanceMode
import com.gs.guanzhen.core.ShootingTemplate
import com.gs.guanzhen.core.StyleDomain
import com.gs.guanzhen.core.TemplateLibrary
import com.gs.guanzhen.core.WatermarkStyle

/**
 * 二级分块拍摄风格画廊（6 大题材分块 × 34 套模板指引 + AI 自动识别入口）
 */
@Composable
fun StyleLibraryOverlay(
    controller: GSCameraController,
    onDismiss: () -> Unit
) {
    val selectedTemplate by controller.selectedTemplate.collectAsState()
    val syncParams by controller.syncTemplateParams.collectAsState()
    var activeDomain by remember { mutableStateOf<StyleDomain?>(null) }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(GSTheme.SheetBackdrop)
            .padding(16.dp)
    ) {
        Column(modifier = Modifier.fillMaxSize()) {
            // Header
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier.fillMaxWidth()
            ) {
                if (activeDomain != null) {
                    IconButton(onClick = { activeDomain = null }) {
                        Icon(Icons.Rounded.ArrowBack, contentDescription = "Back", tint = GSTheme.LakeMist)
                    }
                }
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = activeDomain?.titleZh ?: "拍摄风格与模板库",
                        color = Color.White,
                        fontSize = 19.sp,
                        fontWeight = FontWeight.Bold
                    )
                    Text(
                        text = activeDomain?.subtitleZh ?: "6 大题材分块 · 34 套导演级拍摄指引",
                        color = Color.White.copy(alpha = 0.62f),
                        fontSize = 12.sp
                    )
                }
                IconButton(onClick = onDismiss) {
                    Icon(Icons.Rounded.Close, contentDescription = "Close", tint = Color.White)
                }
            }

            Spacer(Modifier.height(12.dp))

            if (activeDomain == null) {
                // Level 1: AI Auto Director Card + 6 Domain Blocks
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(18.dp))
                        .background(GSTheme.SmokedGlassBase)
                        .border(
                            1.dp,
                            if (selectedTemplate == null) GSTheme.LakePrimary else Color.White.copy(alpha = 0.14f),
                            RoundedCornerShape(18.dp)
                        )
                        .clickable {
                            controller.selectTemplate(null)
                            onDismiss()
                        }
                        .padding(14.dp)
                ) {
                    Column {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Icon(Icons.Rounded.AutoAwesome, contentDescription = null, tint = GSTheme.LakeMist, modifier = Modifier.size(20.dp))
                            Spacer(Modifier.width(8.dp))
                            Column(modifier = Modifier.weight(1f)) {
                                Text("AI 自动识别场景", color = Color.White, fontWeight = FontWeight.Bold, fontSize = 15.sp)
                                Text("端侧实时感知题材与光影，自动切换最优拍摄指引", color = Color.White.copy(alpha = 0.64f), fontSize = 11.5.sp)
                            }
                            if (selectedTemplate == null) {
                                Text("当前生效", color = GSTheme.DeepInk, fontSize = 10.sp, fontWeight = FontWeight.Bold,
                                    modifier = Modifier.background(GSTheme.LakeMist, RoundedCornerShape(50)).padding(horizontal = 8.dp, vertical = 3.dp))
                            }
                        }
                        Spacer(Modifier.height(10.dp))
                        Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
                            Text("套用模板时同步推荐焦段 / 画幅 / LUT", color = Color.White.copy(alpha = 0.80f), fontSize = 12.sp, modifier = Modifier.weight(1f))
                            Switch(
                                checked = syncParams,
                                onCheckedChange = { controller.setSyncTemplateParams(it) },
                                colors = SwitchDefaults.colors(checkedThumbColor = GSTheme.DeepInk, checkedTrackColor = GSTheme.LakePrimary)
                            )
                        }
                    }
                }

                Spacer(Modifier.height(14.dp))

                LazyVerticalGrid(
                    columns = GridCells.Fixed(2),
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                    modifier = Modifier.weight(1f)
                ) {
                    items(StyleDomain.entries) { domain ->
                        val count = TemplateLibrary.inDomain(domain).size
                        val isActiveBlock = selectedTemplate?.domain == domain
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(18.dp))
                                .background(GSTheme.SmokedGlassBase)
                                .border(
                                    1.dp,
                                    if (isActiveBlock) GSTheme.LakePrimary else Color.White.copy(alpha = 0.12f),
                                    RoundedCornerShape(18.dp)
                                )
                                .clickable { activeDomain = domain }
                                .padding(14.dp)
                        ) {
                            Column {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Text(domain.titleZh, color = Color.White, fontWeight = FontWeight.Bold, fontSize = 16.sp, modifier = Modifier.weight(1f))
                                    Text("${count} 套", color = GSTheme.LakeMist, fontSize = 11.sp, fontFamily = FontFamily.Monospace)
                                }
                                Spacer(Modifier.height(6.dp))
                                Text(domain.subtitleZh, color = Color.White.copy(alpha = 0.60f), fontSize = 11.5.sp)
                                Spacer(Modifier.height(10.dp))
                                val previewNames = TemplateLibrary.inDomain(domain).take(3).joinToString(" · ") { it.name }
                                Text(previewNames, color = GSTheme.LakePrimary.copy(alpha = 0.85f), fontSize = 10.5.sp, maxLines = 1)
                            }
                        }
                    }
                }
            } else {
                // Level 2: Horizontal quick-switcher + Template Cards
                Row(
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .horizontalScroll(rememberScrollState())
                ) {
                    StyleDomain.entries.forEach { dom ->
                        val sel = dom == activeDomain
                        Text(
                            text = dom.titleZh,
                            color = if (sel) GSTheme.DeepInk else Color.White.copy(alpha = 0.78f),
                            fontSize = 12.sp,
                            fontWeight = FontWeight.SemiBold,
                            modifier = Modifier
                                .clip(RoundedCornerShape(50))
                                .background(if (sel) GSTheme.LakePrimary else Color.White.copy(alpha = 0.10f))
                                .clickable { activeDomain = dom }
                                .padding(horizontal = 12.dp, vertical = 6.dp)
                        )
                    }
                }
                Spacer(Modifier.height(10.dp))

                val templates = TemplateLibrary.inDomain(activeDomain!!)
                LazyColumn(
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                    modifier = Modifier.weight(1f)
                ) {
                    items(templates, key = { it.id }) { tpl ->
                        TemplateDetailCard(
                            template = tpl,
                            isSelected = selectedTemplate?.id == tpl.id,
                            onSelect = {
                                controller.selectTemplate(tpl)
                                onDismiss()
                            }
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun TemplateDetailCard(
    template: ShootingTemplate,
    isSelected: Boolean,
    onSelect: () -> Unit
) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(18.dp))
            .background(GSTheme.SmokedGlassBase)
            .border(1.dp, if (isSelected) GSTheme.LakePrimary else Color.White.copy(alpha = 0.12f), RoundedCornerShape(18.dp))
            .clickable(onClick = onSelect)
            .padding(14.dp)
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(modifier = Modifier.weight(1f)) {
                Text(template.name, color = Color.White, fontWeight = FontWeight.Bold, fontSize = 16.sp)
                Text(template.schoolTitle, color = GSTheme.LakeMist.copy(alpha = 0.85f), fontSize = 11.5.sp)
            }
            Text(
                text = if (isSelected) "使用中" else "套用模板",
                color = if (isSelected) GSTheme.DeepInk else GSTheme.LakeMist,
                fontSize = 11.sp,
                fontWeight = FontWeight.Bold,
                modifier = Modifier
                    .clip(RoundedCornerShape(50))
                    .background(if (isSelected) GSTheme.LakeMist else GSTheme.LakePrimary.copy(alpha = 0.18f))
                    .padding(horizontal = 10.dp, vertical = 5.dp)
            )
        }
        Spacer(Modifier.height(8.dp))
        Text("① 机位：${template.cameraPositionTip}", color = Color.White.copy(alpha = 0.84f), fontSize = 11.5.sp)
        Text("② 光线：${template.lightingTip}", color = Color.White.copy(alpha = 0.84f), fontSize = 11.5.sp)
        Text("③ 构图：${template.framingTip}", color = Color.White.copy(alpha = 0.84f), fontSize = 11.5.sp)
        Spacer(Modifier.height(8.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            ParamChip("${template.recommendedZoom}x")
            ParamChip(template.preferredAspectRatio.label)
            ParamChip(FilmLUTCatalog.byId(template.recommendedLUTID).name)
        }
    }
}

@Composable
private fun ParamChip(text: String) {
    Text(
        text = text,
        color = Color.White.copy(alpha = 0.82f),
        fontSize = 10.sp,
        fontFamily = FontFamily.Monospace,
        modifier = Modifier
            .background(Color.White.copy(alpha = 0.08f), RoundedCornerShape(50))
            .padding(horizontal = 8.dp, vertical = 3.dp)
    )
}

/**
 * PRO 手动 M 档 + 48 款 65³ 3D LUT 抽屉
 */
@Composable
fun ProManualAndLutDrawer(
    controller: GSCameraController,
    modifier: Modifier = Modifier
) {
    val isManual by controller.isManualMode.collectAsState()
    val iso by controller.manualISO.collectAsState()
    val shutterMs by controller.manualShutterMs.collectAsState()
    val ev by controller.exposureBias.collectAsState()
    val selectedLut by controller.selectedLutId.collectAsState()
    val optics by controller.optics.collectAsState()
    val peaking by controller.isFocusPeakingEnabled.collectAsState()
    val zebra by controller.isZebraEnabled.collectAsState()

    Column(
        modifier = modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(20.dp))
            .background(GSTheme.SmokedGlassBase.copy(alpha = 0.92f))
            .border(0.8.dp, GSTheme.LakeMist.copy(alpha = 0.22f), RoundedCornerShape(20.dp))
            .padding(12.dp)
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text("PRO 手动 M 档 (Camera2)", color = GSTheme.LakeMist, fontWeight = FontWeight.Bold, fontSize = 12.sp, modifier = Modifier.weight(1f))
            Text(
                text = "峰值",
                color = if (peaking) GSTheme.DeepInk else Color.White.copy(alpha = 0.78f),
                fontSize = 10.sp,
                fontWeight = FontWeight.Bold,
                modifier = Modifier
                    .clip(RoundedCornerShape(50))
                    .background(if (peaking) GSTheme.LakePrimary else Color.White.copy(alpha = 0.10f))
                    .clickable { controller.toggleFocusPeaking() }
                    .padding(horizontal = 8.dp, vertical = 3.dp)
            )
            Spacer(Modifier.width(5.dp))
            Text(
                text = "斑马纹",
                color = if (zebra) GSTheme.DeepInk else Color.White.copy(alpha = 0.78f),
                fontSize = 10.sp,
                fontWeight = FontWeight.Bold,
                modifier = Modifier
                    .clip(RoundedCornerShape(50))
                    .background(if (zebra) GSTheme.AlertCoral else Color.White.copy(alpha = 0.10f))
                    .clickable { controller.toggleZebra() }
                    .padding(horizontal = 8.dp, vertical = 3.dp)
            )
            Spacer(Modifier.width(6.dp))
            Switch(
                checked = isManual,
                onCheckedChange = { controller.applyManualProSettings(it, iso, shutterMs) },
                colors = SwitchDefaults.colors(checkedThumbColor = GSTheme.DeepInk, checkedTrackColor = GSTheme.LakePrimary)
            )
        }

        if (isManual) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("ISO $iso", color = Color.White, fontSize = 11.sp, fontFamily = FontFamily.Monospace, modifier = Modifier.width(68.dp))
                Slider(
                    value = iso.toFloat(),
                    onValueChange = { controller.applyManualProSettings(true, it.toInt(), shutterMs) },
                    valueRange = 50f..3200f,
                    colors = SliderDefaults.colors(thumbColor = GSTheme.LakeMist, activeTrackColor = GSTheme.LakePrimary),
                    modifier = Modifier.weight(1f)
                )
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                val denom = (1000f / shutterMs.coerceAtLeast(0.5f)).toInt().coerceAtLeast(1)
                Text("1/${denom}s", color = Color.White, fontSize = 11.sp, fontFamily = FontFamily.Monospace, modifier = Modifier.width(68.dp))
                Slider(
                    value = shutterMs,
                    onValueChange = { controller.applyManualProSettings(true, iso, it) },
                    valueRange = 0.5f..250f,
                    colors = SliderDefaults.colors(thumbColor = GSTheme.LakeMist, activeTrackColor = GSTheme.LakePrimary),
                    modifier = Modifier.weight(1f)
                )
            }
        } else {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(String.format("EV %+.1f", ev), color = Color.White, fontSize = 11.sp, fontFamily = FontFamily.Monospace, modifier = Modifier.width(68.dp))
                Slider(
                    value = ev,
                    onValueChange = { controller.setExposureBias(it) },
                    valueRange = -2.0f..2.0f,
                    colors = SliderDefaults.colors(thumbColor = GSTheme.LakeMist, activeTrackColor = GSTheme.LakePrimary),
                    modifier = Modifier.weight(1f)
                )
            }
        }

        Spacer(Modifier.height(4.dp))
        Text("48 套 65³ 胶片 LUT（强度 ${(optics.lutIntensity * 100).toInt()}%）", color = Color.White.copy(alpha = 0.72f), fontSize = 11.sp)
        Row(
            horizontalArrangement = Arrangement.spacedBy(6.dp),
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 6.dp)
                .horizontalScroll(rememberScrollState())
        ) {
            FilmLUTCatalog.allLUTs.forEach { lut ->
                val active = (selectedLut ?: FilmLUTCatalog.NATURAL_ID) == lut.id
                Text(
                    text = lut.name,
                    color = if (active) GSTheme.DeepInk else Color.White.copy(alpha = 0.85f),
                    fontSize = 11.sp,
                    fontWeight = if (active) FontWeight.Bold else FontWeight.Medium,
                    modifier = Modifier
                        .clip(RoundedCornerShape(50))
                        .background(if (active) GSTheme.LakePrimary else Color.White.copy(alpha = 0.10f))
                        .clickable { controller.setLut(lut.id) }
                        .padding(horizontal = 10.dp, vertical = 5.dp)
                )
            }
        }
    }
}

/**
 * v9.0 胶卷相册 & AI 暗房 3.0 旗舰后期工作台
 * 支持：点按 3D 连续景深重对焦（DepthAnythingV2）· 原图/成片分屏对比帘 · 水平拉直 · 48 套 LUT · 6 画幅 · Real-ESRGAN 2× 超清
 */
@Composable
fun FilmRollAndDarkroomOverlay(
    controller: GSCameraController,
    onDismiss: () -> Unit
) {
    val roll by controller.filmRoll.collectAsState()
    val currentOptics by controller.optics.collectAsState()
    val currentWatermark by controller.watermarkStyle.collectAsState()

    var activePhoto by remember { mutableStateOf<CapturedPhotoItem?>(roll.firstOrNull()) }
    var previewBitmap by remember { mutableStateOf<Bitmap?>(null) }
    var isRenderingPreview by remember { mutableStateOf(false) }
    var isSuperResRunning by remember { mutableStateOf(false) }
    var isExporting by remember { mutableStateOf(false) }

    var enable3DBokeh by remember { mutableStateOf(false) }
    var bokehPreset by remember { mutableStateOf(AperturePreset.F14) }
    var focusX by remember { mutableFloatStateOf(0.5f) }
    var focusY by remember { mutableFloatStateOf(0.5f) }
    var straightenDeg by remember { mutableFloatStateOf(0f) }
    var darkroomLut by remember { mutableStateOf<String?>(FilmLUTCatalog.NATURAL_ID) }
    var darkroomAspect by remember { mutableStateOf(AspectRatioMode.FULL) }
    var darkroomWatermark by remember { mutableStateOf(currentWatermark) }
    var showSplitCompare by remember { mutableStateOf(false) }
    var splitRatio by remember { mutableFloatStateOf(0.5f) }

    LaunchedEffect(activePhoto?.id, enable3DBokeh, bokehPreset, focusX, focusY, straightenDeg, darkroomLut, darkroomAspect) {
        val photo = activePhoto ?: return@LaunchedEffect
        val hasEdits = enable3DBokeh || kotlin.math.abs(straightenDeg) >= 0.3f ||
            (!darkroomLut.isNullOrBlank() && darkroomLut != FilmLUTCatalog.NATURAL_ID) ||
            darkroomAspect != AspectRatioMode.FULL
        if (!hasEdits) {
            previewBitmap = null
            return@LaunchedEffect
        }
        isRenderingPreview = true
        controller.renderDarkroomPreview(
            item = photo,
            enable3DBokeh = enable3DBokeh,
            bokehPreset = bokehPreset,
            focusX = focusX,
            focusY = focusY,
            straightenDegrees = straightenDeg,
            lutId = darkroomLut,
            optics = currentOptics,
            aspectRatio = darkroomAspect
        ) { rendered ->
            previewBitmap = rendered
            isRenderingPreview = false
        }
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(GSTheme.SheetBackdrop)
            .padding(14.dp)
    ) {
        Column(modifier = Modifier.fillMaxSize()) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(modifier = Modifier.weight(1f)) {
                    Text("AI 暗房 3.0 · 观帧胶卷", color = Color.White, fontSize = 17.sp, fontWeight = FontWeight.Bold)
                    Text(
                        if (enable3DBokeh) "点击画面任意位置重选 3D 景深焦点" else "无损重调 65³ LUT / 3D 景深 / 水平拉直 / 2× 超分",
                        color = GSTheme.LakeMist,
                        fontSize = 11.sp
                    )
                }
                if (activePhoto != null && previewBitmap != null) {
                    Text(
                        text = if (showSplitCompare) "关闭对比" else "分屏对比",
                        color = if (showSplitCompare) GSTheme.DeepInk else GSTheme.LakeMist,
                        fontSize = 11.sp,
                        fontWeight = FontWeight.Bold,
                        modifier = Modifier
                            .clip(RoundedCornerShape(50))
                            .background(if (showSplitCompare) GSTheme.LakePrimary else Color.White.copy(alpha = 0.10f))
                            .clickable { showSplitCompare = !showSplitCompare }
                            .padding(horizontal = 10.dp, vertical = 5.dp)
                    )
                }
                IconButton(onClick = onDismiss) {
                    Icon(Icons.Rounded.Close, contentDescription = "Close", tint = Color.White)
                }
            }

            if (roll.size > 1) {
                Row(
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(vertical = 6.dp)
                        .horizontalScroll(rememberScrollState())
                ) {
                    roll.take(12).forEach { item ->
                        val isSel = item.id == activePhoto?.id
                        val thumb = remember(item.filePath) { BitmapFactory.decodeFile(item.filePath) }
                        if (thumb != null) {
                            Image(
                                bitmap = thumb.asImageBitmap(),
                                contentDescription = item.templateName,
                                contentScale = ContentScale.Crop,
                                modifier = Modifier
                                    .size(44.dp)
                                    .clip(RoundedCornerShape(8.dp))
                                    .border(if (isSel) 2.dp else 0.7.dp, if (isSel) GSTheme.LakeMist else Color.White.copy(alpha = 0.2f), RoundedCornerShape(8.dp))
                                    .clickable {
                                        activePhoto = item
                                        previewBitmap = null
                                    }
                            )
                        }
                    }
                }
            } else {
                Spacer(Modifier.height(6.dp))
            }

            val photo = activePhoto
            if (photo == null) {
                Box(modifier = Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) {
                    Text("尚未拍摄照片，按下快门即自动收录至观帧胶卷", color = Color.White.copy(alpha = 0.6f), fontSize = 13.sp)
                }
            } else {
                val origBmp = remember(photo.filePath) { BitmapFactory.decodeFile(photo.filePath) }
                val shownBmp = previewBitmap ?: origBmp

                // 主预览画布（支持点按 3D 景深重对焦 + 原图/成片分屏对比帘）
                BoxWithConstraints(
                    modifier = Modifier
                        .weight(1f)
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(16.dp))
                        .background(Color.Black)
                        .pointerInput(enable3DBokeh) {
                            detectTapGestures { offset ->
                                if (enable3DBokeh && size.width > 0 && size.height > 0) {
                                    focusX = (offset.x / size.width).coerceIn(0.08f, 0.92f)
                                    focusY = (offset.y / size.height).coerceIn(0.08f, 0.92f)
                                }
                            }
                        }
                ) {
                    val canvasW = maxWidth
                    val canvasH = maxHeight
                    if (shownBmp != null) {
                        Image(
                            bitmap = shownBmp.asImageBitmap(),
                            contentDescription = photo.templateName,
                            contentScale = ContentScale.Fit,
                            modifier = Modifier.fillMaxSize()
                        )
                    }
                    if (showSplitCompare && origBmp != null && previewBitmap != null) {
                        Box(
                            modifier = Modifier
                                .fillMaxHeight()
                                .fillMaxWidth(splitRatio.coerceIn(0.08f, 0.92f))
                                .clipToBounds()
                        ) {
                            Image(
                                bitmap = origBmp.asImageBitmap(),
                                contentDescription = "Original",
                                contentScale = ContentScale.Fit,
                                modifier = Modifier.size(canvasW, canvasH)
                            )
                        }
                        Box(
                            modifier = Modifier
                                .offset { IntOffset((constraints.maxWidth * splitRatio).roundToInt() - 1, 0) }
                                .fillMaxHeight()
                                .width(2.dp)
                                .background(GSTheme.LakeMist)
                        )
                    }
                    if (enable3DBokeh) {
                        Box(
                            modifier = Modifier
                                .offset {
                                    IntOffset(
                                        (constraints.maxWidth * focusX).roundToInt() - 16,
                                        (constraints.maxHeight * focusY).roundToInt() - 16
                                    )
                                }
                                .size(32.dp)
                                .border(1.8.dp, GSTheme.LakeMist, CircleShape)
                        )
                    }
                    if (isRenderingPreview) {
                        CircularProgressIndicator(
                            color = GSTheme.LakeMist,
                            strokeWidth = 2.dp,
                            modifier = Modifier.align(Alignment.TopEnd).padding(10.dp).size(18.dp)
                        )
                    }
                }

                if (showSplitCompare && previewBitmap != null) {
                    Slider(
                        value = splitRatio,
                        onValueChange = { splitRatio = it },
                        valueRange = 0.1f..0.9f,
                        colors = SliderDefaults.colors(thumbColor = GSTheme.LakeMist, activeTrackColor = GSTheme.LakePrimary)
                    )
                }

                Spacer(Modifier.height(8.dp))

                // 暗房专业调色与 3D 景深控制台
                Column(
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(258.dp)
                        .clip(RoundedCornerShape(16.dp))
                        .background(GSTheme.SmokedGlassBase)
                        .padding(12.dp)
                        .verticalScroll(rememberScrollState())
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text("${photo.score} 分", color = GSTheme.LakeMist, fontWeight = FontWeight.Bold, fontSize = 14.sp, fontFamily = FontFamily.Monospace)
                        Spacer(Modifier.width(8.dp))
                        Text("${photo.templateName} · ${photo.exifSummary}", color = Color.White.copy(alpha = 0.80f), fontSize = 11.sp, maxLines = 1)
                    }

                    // 3D 连续景深重对焦开关与光圈档位
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text("3D 景深重对焦 (DepthV2)", color = Color.White, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f))
                        Switch(
                            checked = enable3DBokeh,
                            onCheckedChange = { enable3DBokeh = it },
                            colors = SwitchDefaults.colors(checkedThumbColor = GSTheme.DeepInk, checkedTrackColor = GSTheme.LakePrimary)
                        )
                    }
                    if (enable3DBokeh) {
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            AperturePreset.entries.forEach { ap ->
                                val sel = ap == bokehPreset
                                Text(
                                    text = ap.label,
                                    color = if (sel) GSTheme.DeepInk else Color.White.copy(alpha = 0.82f),
                                    fontSize = 11.sp,
                                    fontFamily = FontFamily.Monospace,
                                    fontWeight = FontWeight.Bold,
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(50))
                                        .background(if (sel) GSTheme.LakePrimary else Color.White.copy(alpha = 0.10f))
                                        .clickable { bokehPreset = ap }
                                        .padding(horizontal = 9.dp, vertical = 4.dp)
                                )
                            }
                        }
                    }

                    // 水平拉直精调滑杆
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(String.format("拉直 %+.1f°", straightenDeg), color = Color.White, fontSize = 11.sp, fontFamily = FontFamily.Monospace, modifier = Modifier.width(74.dp))
                        Slider(
                            value = straightenDeg,
                            onValueChange = { straightenDeg = it },
                            valueRange = -10f..10f,
                            colors = SliderDefaults.colors(thumbColor = GSTheme.LakeMist, activeTrackColor = GSTheme.LakePrimary),
                            modifier = Modifier.weight(1f)
                        )
                    }

                    // 48 套 LUT + 6 画幅 + 4 水印快捷行
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.horizontalScroll(rememberScrollState())) {
                        FilmLUTCatalog.allLUTs.forEach { lut ->
                            val sel = (darkroomLut ?: FilmLUTCatalog.NATURAL_ID) == lut.id
                            Text(
                                text = lut.name,
                                color = if (sel) GSTheme.DeepInk else Color.White.copy(alpha = 0.82f),
                                fontSize = 11.sp,
                                modifier = Modifier
                                    .clip(RoundedCornerShape(50))
                                    .background(if (sel) GSTheme.LakePrimary else Color.White.copy(alpha = 0.10f))
                                    .clickable { darkroomLut = lut.id }
                                    .padding(horizontal = 9.dp, vertical = 4.dp)
                            )
                        }
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.horizontalScroll(rememberScrollState())) {
                        AspectRatioMode.entries.forEach { ar ->
                            val sel = ar == darkroomAspect
                            Text(
                                text = ar.label,
                                color = if (sel) GSTheme.DeepInk else Color.White.copy(alpha = 0.80f),
                                fontSize = 10.5.sp,
                                fontFamily = FontFamily.Monospace,
                                modifier = Modifier
                                    .clip(RoundedCornerShape(50))
                                    .background(if (sel) GSTheme.LakeMist else Color.White.copy(alpha = 0.08f))
                                    .clickable { darkroomAspect = ar }
                                    .padding(horizontal = 8.dp, vertical = 3.dp)
                            )
                        }
                        WatermarkStyle.entries.forEach { wm ->
                            val sel = wm == darkroomWatermark
                            Text(
                                text = wm.titleZh,
                                color = if (sel) GSTheme.DeepInk else Color.White.copy(alpha = 0.78f),
                                fontSize = 10.5.sp,
                                modifier = Modifier
                                    .clip(RoundedCornerShape(50))
                                    .background(if (sel) GSTheme.LakePrimary else Color.White.copy(alpha = 0.08f))
                                    .clickable { darkroomWatermark = wm }
                                    .padding(horizontal = 8.dp, vertical = 3.dp)
                            )
                        }
                    }

                    // 导出暗房精修 & Real-ESRGAN 2× 超清双按键
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                        Button(
                            enabled = !isExporting && !isSuperResRunning,
                            onClick = {
                                isExporting = true
                                controller.exportDarkroomEdit(
                                    item = photo,
                                    enable3DBokeh = enable3DBokeh,
                                    bokehPreset = bokehPreset,
                                    focusX = focusX,
                                    focusY = focusY,
                                    straightenDegrees = straightenDeg,
                                    lutId = darkroomLut,
                                    optics = currentOptics,
                                    aspectRatio = darkroomAspect,
                                    watermark = darkroomWatermark
                                ) { saved ->
                                    isExporting = false
                                    if (saved != null) activePhoto = saved
                                }
                            },
                            colors = ButtonDefaults.buttonColors(containerColor = GSTheme.LakePrimary, contentColor = GSTheme.DeepInk),
                            modifier = Modifier.weight(1f)
                        ) {
                            Text(if (isExporting) "导出中..." else "无损保存暗房成片", fontSize = 12.sp, fontWeight = FontWeight.Bold)
                        }

                        Button(
                            enabled = !isSuperResRunning && !isExporting,
                            onClick = {
                                isSuperResRunning = true
                                controller.runDarkroomSuperRes(photo) { updated ->
                                    isSuperResRunning = false
                                    if (updated != null) activePhoto = updated
                                }
                            },
                            colors = ButtonDefaults.buttonColors(containerColor = Color.White.copy(alpha = 0.14f), contentColor = GSTheme.LakeMist),
                            modifier = Modifier.weight(1f)
                        ) {
                            Text(if (isSuperResRunning) "2× 重建中..." else "Real-ESRGAN 2× 超分", fontSize = 12.sp, fontWeight = FontWeight.Bold)
                        }
                    }
                }
            }
        }
    }
}

/**
 * 冰芯 2.0 设置中心（性能温控档位 + 实时温度状态 + 4 款水印相框）
 */
@Composable
fun SettingsOverlay(
    controller: GSCameraController,
    onDismiss: () -> Unit
) {
    val perfMode by controller.performanceMode.collectAsState()
    val policy by controller.thermalPolicy.collectAsState()
    val watermark by controller.watermarkStyle.collectAsState()
    val syncParams by controller.syncTemplateParams.collectAsState()

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(GSTheme.SheetBackdrop)
            .padding(16.dp)
    ) {
        LazyColumn(verticalArrangement = Arrangement.spacedBy(12.dp), modifier = Modifier.fillMaxSize()) {
            item {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text("GS Frame v9.0 设置", color = Color.White, fontSize = 19.sp, fontWeight = FontWeight.Bold)
                        Text("冰芯 2.0 状态：${policy.thermalTitle} · ${policy.detectorTrack.label}", color = GSTheme.LakeMist, fontSize = 12.sp)
                    }
                    IconButton(onClick = onDismiss) {
                        Icon(Icons.Rounded.Close, contentDescription = "Close", tint = Color.White)
                    }
                }
            }

            item {
                Text("冰芯 2.0 性能与温控模式", color = Color.White.copy(alpha = 0.72f), fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
            }
            items(PerformanceMode.entries) { mode ->
                val sel = mode == perfMode
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(14.dp))
                        .background(GSTheme.SmokedGlassBase)
                        .border(1.dp, if (sel) GSTheme.LakePrimary else Color.White.copy(alpha = 0.10f), RoundedCornerShape(14.dp))
                        .clickable { controller.setPerformanceMode(mode) }
                        .padding(12.dp)
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text(mode.titleZh, color = Color.White, fontWeight = FontWeight.Bold, fontSize = 14.sp)
                        Text(mode.subtitle, color = Color.White.copy(alpha = 0.62f), fontSize = 11.5.sp)
                    }
                    if (sel) Icon(Icons.Rounded.Check, contentDescription = null, tint = GSTheme.LakeMist)
                }
            }

            item {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(14.dp))
                        .background(GSTheme.SmokedGlassBase)
                        .padding(12.dp)
                ) {
                    Text("套用风格模板时自动同步推荐焦段/画幅/LUT", color = Color.White, fontSize = 13.sp, modifier = Modifier.weight(1f))
                    Switch(
                        checked = syncParams,
                        onCheckedChange = { controller.setSyncTemplateParams(it) },
                        colors = SwitchDefaults.colors(checkedThumbColor = GSTheme.DeepInk, checkedTrackColor = GSTheme.LakePrimary)
                    )
                }
            }

            item {
                Text("高定胶片水印相框", color = Color.White.copy(alpha = 0.72f), fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
            }
            items(WatermarkStyle.entries) { style ->
                val sel = style == watermark
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(14.dp))
                        .background(GSTheme.SmokedGlassBase)
                        .border(1.dp, if (sel) GSTheme.LakePrimary else Color.White.copy(alpha = 0.10f), RoundedCornerShape(14.dp))
                        .clickable { controller.setWatermarkStyle(style) }
                        .padding(12.dp)
                ) {
                    Text(style.titleZh, color = Color.White, fontSize = 13.5.sp, modifier = Modifier.weight(1f))
                    if (sel) Icon(Icons.Rounded.Check, contentDescription = null, tint = GSTheme.LakeMist)
                }
            }
        }
    }
}
