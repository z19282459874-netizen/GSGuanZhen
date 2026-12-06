package com.gs.guanzhen.ui

import android.graphics.BitmapFactory
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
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
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.gs.guanzhen.camera.GSCameraController
import com.gs.guanzhen.core.CapturedPhotoItem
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
            Text(if (isManual) "手动" else "自动曝光", color = Color.White.copy(alpha = 0.72f), fontSize = 11.sp)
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
 * 胶卷相册 & Real-ESRGAN 2× AI 暗房超分弹窗
 */
@Composable
fun FilmRollAndDarkroomOverlay(
    controller: GSCameraController,
    onDismiss: () -> Unit
) {
    val roll by controller.filmRoll.collectAsState()
    var activePhoto by remember { mutableStateOf<CapturedPhotoItem?>(roll.firstOrNull()) }
    var isSuperResRunning by remember { mutableStateOf(false) }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(GSTheme.SheetBackdrop)
            .padding(16.dp)
    ) {
        Column(modifier = Modifier.fillMaxSize()) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("观帧胶卷 · AI 暗房", color = Color.White, fontSize = 18.sp, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                IconButton(onClick = onDismiss) {
                    Icon(Icons.Rounded.Close, contentDescription = "Close", tint = Color.White)
                }
            }
            Spacer(Modifier.height(10.dp))

            val photo = activePhoto
            if (photo == null) {
                Box(modifier = Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) {
                    Text("尚未拍摄照片，按下快门即自动收录至观帧胶卷", color = Color.White.copy(alpha = 0.6f), fontSize = 13.sp)
                }
            } else {
                val bmp = remember(photo.filePath) { BitmapFactory.decodeFile(photo.filePath) }
                if (bmp != null) {
                    Image(
                        bitmap = bmp.asImageBitmap(),
                        contentDescription = photo.templateName,
                        contentScale = ContentScale.Fit,
                        modifier = Modifier
                            .weight(1f)
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(16.dp))
                            .background(Color.Black)
                    )
                }
                Spacer(Modifier.height(12.dp))
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(16.dp))
                        .background(GSTheme.SmokedGlassBase)
                        .padding(12.dp)
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text("${photo.score} 分", color = GSTheme.LakeMist, fontWeight = FontWeight.Bold, fontSize = 15.sp, fontFamily = FontFamily.Monospace)
                        Spacer(Modifier.width(10.dp))
                        Text("${photo.templateName} · ${photo.lutName}", color = Color.White, fontWeight = FontWeight.SemiBold, fontSize = 14.sp)
                    }
                    Spacer(Modifier.height(4.dp))
                    Text(photo.exifSummary, color = Color.White.copy(alpha = 0.62f), fontSize = 11.sp, fontFamily = FontFamily.Monospace)
                    Text(photo.critique, color = Color.White.copy(alpha = 0.78f), fontSize = 12.sp)
                    Spacer(Modifier.height(10.dp))
                    Button(
                        enabled = !isSuperResRunning,
                        onClick = {
                            isSuperResRunning = true
                            controller.runDarkroomSuperRes(photo) { updated ->
                                isSuperResRunning = false
                                if (updated != null) activePhoto = updated
                            }
                        },
                        colors = ButtonDefaults.buttonColors(containerColor = GSTheme.LakePrimary, contentColor = GSTheme.DeepInk),
                        modifier = Modifier.fillMaxWidth()
                    ) {
                        if (isSuperResRunning) {
                            CircularProgressIndicator(modifier = Modifier.size(16.dp), strokeWidth = 2.dp, color = GSTheme.DeepInk)
                            Spacer(Modifier.width(8.dp))
                            Text("Real-ESRGAN 2× 暗房重建中...", fontWeight = FontWeight.Bold)
                        } else {
                            Text("AI 暗房 Real-ESRGAN 2× 超分辨率重构", fontWeight = FontWeight.Bold)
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
                        Text("GS Frame v8.2 设置", color = Color.White, fontSize = 19.sp, fontWeight = FontWeight.Bold)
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
