#!/usr/bin/env python3
"""
GS Frame / GS 观帧 v8.0 — Offline CoreML 12-Engine 3-Track Ultra-Flagship Model Exporter
Exports:
  --- Ultra Track (A17 Pro / A18 / A19 Flagship Nominal) ---
  1. YOLO11x.mlpackage            (FP16 + NMS, 80 COCO classes, ~109 MB, mAP 54.7)
  2. DeepLabV3Ultra.mlpackage     (ResNet101 512x512 semantic segmentation FP16, ~116 MB)
  3. DepthAnythingV2Base.mlpackage(Depth Anything V2 Base 518x518 FP16 precision 3D depth, ~188 MB)
  4. SubjectReID.mlpackage        (DINOv2-Small 224x224 384-D L2 visual appearance embedder FP16, ~43 MB)
  --- Pro Balanced Track ---
  5. YOLO11m.mlpackage            (FP16 + NMS, 80 COCO classes, ~39 MB)
  6. DeepLabV3.mlpackage          (ResNet50 384x384 semantic segmentation FP16, ~70 MB)
  7. DepthAnythingV2.mlpackage    (Depth Anything V2 Small 392x392 FP16 fast 3D depth, ~48 MB)
  8. AestheticSceneNet.mlpackage  (EfficientNet-V2-M FP16 1000-class scene & atmosphere net, ~102 MB)
  9. DarkroomSuperRes.mlpackage   (Real-ESRGAN x2plus RRDBNet FP16 2x AI super-res & denoise, ~32 MB)
  --- Cool Lite Track ---
 10. YOLO11n.mlpackage            (FP16 + NMS, low-power detector, ~5 MB)
 11. DeepLabV3Lite.mlpackage      (MobileNetV3-Large 320x320 segmentation FP16, ~21 MB)
 12. AestheticSceneNetLite.mlpackage (MobileNetV3-Large 224x224 1000-class scene net FP16, ~10 MB)
into GSGuanZhen/Resources/Models/ for Xcode coremlc compilation into the IPA.
"""
import os
import shutil
import sys
import urllib.request
import torch
import torch.nn as nn
import torch.nn.functional as F
import torchvision
import coremltools as ct
from ultralytics import YOLO

OUT_DIR = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "GSGuanZhen", "Resources", "Models"
)
os.makedirs(OUT_DIR, exist_ok=True)


# ---------------------------------------------------------------------------
# 1. YOLO11m (Existing Real-time 80-Class Object Detector)
# ---------------------------------------------------------------------------
def export_yolo11m():
    dst = os.path.join(OUT_DIR, "YOLO11m.mlpackage")
    if os.path.exists(dst):
        print(f"[Cache Hit] {dst} already exists, skipping YOLO11m export.")
        return

    print("[1/5] Exporting YOLO11m FP16 + NMS CoreML package...")
    model = YOLO("yolo11m.pt")
    exported_path = str(model.export(format="coreml", nms=True, half=True, imgsz=640))
    if os.path.exists(dst):
        shutil.rmtree(dst)
    shutil.move(exported_path, dst)
    print(f"[OK] Saved {dst}")


# ---------------------------------------------------------------------------
# 2. DeepLabV3 ResNet50 (Existing Semantic Segmentation)
# ---------------------------------------------------------------------------
class DeepLabArgmaxWrapper(nn.Module):
    def __init__(self, backbone):
        super().__init__()
        self.backbone = backbone

    def forward(self, x):
        mean = torch.tensor([0.485, 0.456, 0.406], dtype=x.dtype, device=x.device).view(1, 3, 1, 1)
        std = torch.tensor([0.229, 0.224, 0.225], dtype=x.dtype, device=x.device).view(1, 3, 1, 1)
        normed = (x - mean) / std
        logits = self.backbone(normed)["out"]
        seg = torch.argmax(logits, dim=1).squeeze(0).to(torch.int32)
        return seg


def export_deeplabv3():
    dst = os.path.join(OUT_DIR, "DeepLabV3.mlpackage")
    if os.path.exists(dst):
        print(f"[Cache Hit] {dst} already exists, skipping DeepLabV3 export.")
        return

    print("[2/5] Exporting DeepLabV3 ResNet50 FP16 CoreML package...")
    weights = torchvision.models.segmentation.DeepLabV3_ResNet50_Weights.DEFAULT
    base = torchvision.models.segmentation.deeplabv3_resnet50(weights=weights).eval()
    wrapper = DeepLabArgmaxWrapper(base).eval()

    example_input = torch.rand(1, 3, 384, 384)
    with torch.no_grad():
        traced = torch.jit.trace(wrapper, example_input)

    mlmodel = ct.convert(
        traced,
        inputs=[
            ct.ImageType(
                name="image",
                shape=example_input.shape,
                scale=1.0 / 255.0,
                color_layout=ct.colorlayout.RGB,
            )
        ],
        outputs=[ct.TensorType(name="semanticPredictions")],
        compute_precision=ct.precision.FLOAT16,
        minimum_deployment_target=ct.target.iOS16,
    )
    mlmodel.author = "GS Frame Studio"
    mlmodel.short_description = "DeepLabV3 ResNet50 Semantic Scene Segmentation (FP16)"
    mlmodel.save(dst)
    print(f"[OK] Saved {dst}")


# ---------------------------------------------------------------------------
# 3. Depth Anything V2 Small (NEW True 3D Monocular Depth Estimation)
# ---------------------------------------------------------------------------
class DepthAnythingV2Wrapper(nn.Module):
    def __init__(self, hf_model):
        super().__init__()
        self.model = hf_model

    def forward(self, x):
        # Input x: [1, 3, 392, 392] in [0, 1]
        mean = torch.tensor([0.485, 0.456, 0.406], dtype=x.dtype, device=x.device).view(1, 3, 1, 1)
        std = torch.tensor([0.229, 0.224, 0.225], dtype=x.dtype, device=x.device).view(1, 3, 1, 1)
        normed = (x - mean) / std
        out = self.model(pixel_values=normed, return_dict=False)
        depth = out[0]  # [1, 392, 392], higher = closer
        # Min-max normalize to [0, 1] inside graph so Swift gets a clean relative depth map
        d_min = depth.amin(dim=(1, 2), keepdim=True)
        d_max = depth.amax(dim=(1, 2), keepdim=True)
        norm_depth = (depth - d_min) / (d_max - d_min + 1e-5)
        return norm_depth.squeeze(0)  # [392, 392]


def export_depth_anything_v2():
    dst = os.path.join(OUT_DIR, "DepthAnythingV2.mlpackage")
    if os.path.exists(dst):
        print(f"[Cache Hit] {dst} already exists, skipping DepthAnythingV2 export.")
        return

    print("[3/5] Exporting Depth Anything V2 Small FP16 CoreML package...")
    from transformers import AutoModelForDepthEstimation

    hf_model = AutoModelForDepthEstimation.from_pretrained(
        "depth-anything/Depth-Anything-V2-Small-hf",
        attn_implementation="eager",
    ).eval()
    wrapper = DepthAnythingV2Wrapper(hf_model).eval()

    # 392 = 28 * 14 (exact ViT-14 patch multiple, crisp depth map + fast ANE inference)
    # coremltools does not implement PyTorch 'upsample_bicubic2d'; safely map bicubic -> bilinear during trace
    example_input = torch.rand(1, 3, 392, 392)
    orig_interpolate = F.interpolate

    def _coreml_safe_interpolate(*args, **kwargs):
        if kwargs.get("mode") == "bicubic":
            kwargs["mode"] = "bilinear"
            kwargs.pop("antialias", None)
        return orig_interpolate(*args, **kwargs)

    F.interpolate = _coreml_safe_interpolate
    try:
        with torch.no_grad():
            traced = torch.jit.trace(wrapper, example_input)
    finally:
        F.interpolate = orig_interpolate

    mlmodel = ct.convert(
        traced,
        inputs=[
            ct.ImageType(
                name="image",
                shape=example_input.shape,
                scale=1.0 / 255.0,
                color_layout=ct.colorlayout.RGB,
            )
        ],
        outputs=[ct.TensorType(name="depthMap")],
        compute_precision=ct.precision.FLOAT16,
        minimum_deployment_target=ct.target.iOS16,
    )
    mlmodel.author = "GS Frame Studio"
    mlmodel.short_description = "Depth Anything V2 Small Monocular 3D Depth Map (FP16)"
    mlmodel.save(dst)
    print(f"[OK] Saved {dst}")


# ---------------------------------------------------------------------------
# 4. AestheticSceneNet (NEW EfficientNet-V2-M 1000-Class Scene & Atmosphere)
# ---------------------------------------------------------------------------
class AestheticSceneWrapper(nn.Module):
    def __init__(self, backbone):
        super().__init__()
        self.backbone = backbone

    def forward(self, x):
        mean = torch.tensor([0.485, 0.456, 0.406], dtype=x.dtype, device=x.device).view(1, 3, 1, 1)
        std = torch.tensor([0.229, 0.224, 0.225], dtype=x.dtype, device=x.device).view(1, 3, 1, 1)
        normed = (x - mean) / std
        logits = self.backbone(normed)
        probs = F.softmax(logits, dim=1).squeeze(0)  # [1000]
        return probs


def export_aesthetic_scene_net():
    dst = os.path.join(OUT_DIR, "AestheticSceneNet.mlpackage")
    if os.path.exists(dst):
        print(f"[Cache Hit] {dst} already exists, skipping AestheticSceneNet export.")
        return

    print("[4/5] Exporting AestheticSceneNet (EfficientNet-V2-M FP16) CoreML package...")
    weights = torchvision.models.EfficientNet_V2_M_Weights.DEFAULT
    base = torchvision.models.efficientnet_v2_m(weights=weights).eval()
    wrapper = AestheticSceneWrapper(base).eval()

    example_input = torch.rand(1, 3, 384, 384)
    with torch.no_grad():
        traced = torch.jit.trace(wrapper, example_input)

    mlmodel = ct.convert(
        traced,
        inputs=[
            ct.ImageType(
                name="image",
                shape=example_input.shape,
                scale=1.0 / 255.0,
                color_layout=ct.colorlayout.RGB,
            )
        ],
        outputs=[ct.TensorType(name="sceneProbs")],
        compute_precision=ct.precision.FLOAT16,
        minimum_deployment_target=ct.target.iOS16,
    )
    mlmodel.author = "GS Frame Studio"
    mlmodel.short_description = "EfficientNet-V2-M 1000-Class Scene & Aesthetic Atmosphere Recognizer (FP16)"
    mlmodel.save(dst)
    print(f"[OK] Saved {dst}")


# ---------------------------------------------------------------------------
# 5. DarkroomSuperRes (NEW Real-ESRGAN x2plus RRDBNet 2x AI Super-Res & Denoise)
# ---------------------------------------------------------------------------
class ResidualDenseBlock(nn.Module):
    def __init__(self, num_feat=64, num_grow_ch=32):
        super().__init__()
        self.conv1 = nn.Conv2d(num_feat, num_grow_ch, 3, 1, 1)
        self.conv2 = nn.Conv2d(num_feat + num_grow_ch, num_grow_ch, 3, 1, 1)
        self.conv3 = nn.Conv2d(num_feat + 2 * num_grow_ch, num_grow_ch, 3, 1, 1)
        self.conv4 = nn.Conv2d(num_feat + 3 * num_grow_ch, num_grow_ch, 3, 1, 1)
        self.conv5 = nn.Conv2d(num_feat + 4 * num_grow_ch, num_feat, 3, 1, 1)
        self.lrelu = nn.LeakyReLU(negative_slope=0.2, inplace=True)

    def forward(self, x):
        x1 = self.lrelu(self.conv1(x))
        x2 = self.lrelu(self.conv2(torch.cat((x, x1), 1)))
        x3 = self.lrelu(self.conv3(torch.cat((x, x1, x2), 1)))
        x4 = self.lrelu(self.conv4(torch.cat((x, x1, x2, x3), 1)))
        x5 = self.conv5(torch.cat((x, x1, x2, x3, x4), 1))
        return x5 * 0.2 + x


class RRDB(nn.Module):
    def __init__(self, num_feat, num_grow_ch=32):
        super().__init__()
        self.rdb1 = ResidualDenseBlock(num_feat, num_grow_ch)
        self.rdb2 = ResidualDenseBlock(num_feat, num_grow_ch)
        self.rdb3 = ResidualDenseBlock(num_feat, num_grow_ch)

    def forward(self, x):
        out = self.rdb1(x)
        out = self.rdb2(out)
        out = self.rdb3(out)
        return out * 0.2 + x


class RealESRGANx2Net(nn.Module):
    """Exact pure-PyTorch RRDBNet matching official RealESRGAN_x2plus.pth weights."""
    def __init__(self, num_in_ch=3, num_out_ch=3, num_feat=64, num_block=23, num_grow_ch=32):
        super().__init__()
        # RealESRGAN x2plus applies 2x pixel_unshuffle before conv_first (3 -> 12 channels)
        self.conv_first = nn.Conv2d(num_in_ch * 4, num_feat, 3, 1, 1)
        self.body = nn.Sequential(*[RRDB(num_feat=num_feat, num_grow_ch=num_grow_ch) for _ in range(num_block)])
        self.conv_body = nn.Conv2d(num_feat, num_feat, 3, 1, 1)
        self.conv_up1 = nn.Conv2d(num_feat, num_feat, 3, 1, 1)
        self.conv_up2 = nn.Conv2d(num_feat, num_feat, 3, 1, 1)
        self.conv_hr = nn.Conv2d(num_feat, num_feat, 3, 1, 1)
        self.conv_last = nn.Conv2d(num_feat, num_out_ch, 3, 1, 1)
        self.lrelu = nn.LeakyReLU(negative_slope=0.2, inplace=True)

    def forward(self, x):
        # Input [1, 3, 256, 256] in [0, 1] -> pixel_unshuffle(2) -> [1, 12, 128, 128]
        b, c, h, w = x.shape
        feat_in = x.view(b, c, h // 2, 2, w // 2, 2).permute(0, 1, 3, 5, 2, 4).reshape(b, c * 4, h // 2, w // 2)
        feat = self.conv_first(feat_in)
        body_feat = self.conv_body(self.body(feat))
        feat = feat + body_feat
        # 2x upsample (128 -> 256)
        feat = self.lrelu(self.conv_up1(F.interpolate(feat, scale_factor=2.0, mode="nearest")))
        # 2x upsample (256 -> 512)
        feat = self.lrelu(self.conv_up2(F.interpolate(feat, scale_factor=2.0, mode="nearest")))
        out = self.conv_last(self.lrelu(self.conv_hr(feat)))
        # Clamp to [0, 255] for CoreML ImageType output
        return torch.clamp(out, 0.0, 1.0) * 255.0


def export_darkroom_super_res():
    dst = os.path.join(OUT_DIR, "DarkroomSuperRes.mlpackage")
    if os.path.exists(dst):
        print(f"[Cache Hit] {dst} already exists, skipping DarkroomSuperRes export.")
        return

    print("[5/5] Exporting DarkroomSuperRes (Real-ESRGAN x2plus FP16) CoreML package...")
    weights_path = os.path.join(OUT_DIR, "_realesrgan_x2plus.pth")
    if not os.path.exists(weights_path):
        url = "https://github.com/xinntao/Real-ESRGAN/releases/download/v0.2.1/RealESRGAN_x2plus.pth"
        print(f"Downloading {url}...")
        urllib.request.urlretrieve(url, weights_path)

    ckpt = torch.load(weights_path, map_location="cpu")
    state_dict = ckpt.get("params_ema", ckpt.get("params", ckpt))
    net = RealESRGANx2Net().eval()
    net.load_state_dict(state_dict, strict=True)

    example_input = torch.rand(1, 3, 256, 256)
    with torch.no_grad():
        traced = torch.jit.trace(net, example_input)

    mlmodel = ct.convert(
        traced,
        inputs=[
            ct.ImageType(
                name="image",
                shape=example_input.shape,
                scale=1.0 / 255.0,
                color_layout=ct.colorlayout.RGB,
            )
        ],
        outputs=[
            ct.ImageType(
                name="enhancedImage",
                color_layout=ct.colorlayout.RGB,
            )
        ],
        compute_precision=ct.precision.FLOAT16,
        minimum_deployment_target=ct.target.iOS16,
    )
    mlmodel.author = "GS Frame Studio"
    mlmodel.short_description = "Real-ESRGAN x2plus Offline AI Darkroom 2x Super-Resolution & Denoise (FP16)"
    mlmodel.save(dst)

    if os.path.exists(weights_path):
        os.remove(weights_path)
    print(f"[OK] Saved {dst}")


# ---------------------------------------------------------------------------
# 6. YOLO11n (v5.2 Cool Lite Track: Ultra-Fast Low-Power 80-Class Detector)
# ---------------------------------------------------------------------------
def export_yolo11n():
    dst = os.path.join(OUT_DIR, "YOLO11n.mlpackage")
    if os.path.exists(dst):
        print(f"[Cache Hit] {dst} already exists, skipping YOLO11n export.")
        return

    print("[6/8] Exporting YOLO11n FP16 + NMS CoreML package (Cool Lite Track)...")
    model = YOLO("yolo11n.pt")
    exported_path = str(model.export(format="coreml", nms=True, half=True, imgsz=640))
    if os.path.exists(dst):
        shutil.rmtree(dst)
    shutil.move(exported_path, dst)
    print(f"[OK] Saved {dst}")


# ---------------------------------------------------------------------------
# 7. DeepLabV3Lite (v5.2 Cool Lite Track: MobileNetV3-Large Semantic Seg)
# ---------------------------------------------------------------------------
def export_deeplabv3_lite():
    dst = os.path.join(OUT_DIR, "DeepLabV3Lite.mlpackage")
    if os.path.exists(dst):
        print(f"[Cache Hit] {dst} already exists, skipping DeepLabV3Lite export.")
        return

    print("[7/8] Exporting DeepLabV3-MobileNetV3-Large FP16 CoreML package (Cool Lite Track)...")
    weights = torchvision.models.segmentation.DeepLabV3_MobileNet_V3_Large_Weights.DEFAULT
    base = torchvision.models.segmentation.deeplabv3_mobilenet_v3_large(weights=weights).eval()
    wrapper = DeepLabArgmaxWrapper(base).eval()

    example_input = torch.rand(1, 3, 320, 320)
    with torch.no_grad():
        traced = torch.jit.trace(wrapper, example_input)

    mlmodel = ct.convert(
        traced,
        inputs=[
            ct.ImageType(
                name="image",
                shape=example_input.shape,
                scale=1.0 / 255.0,
                color_layout=ct.colorlayout.RGB,
            )
        ],
        outputs=[ct.TensorType(name="semanticPredictions")],
        compute_precision=ct.precision.FLOAT16,
        minimum_deployment_target=ct.target.iOS16,
    )
    mlmodel.author = "GS Frame Studio"
    mlmodel.short_description = "DeepLabV3 MobileNetV3-Large Low-Power Semantic Segmentation (FP16)"
    mlmodel.save(dst)
    print(f"[OK] Saved {dst}")


# ---------------------------------------------------------------------------
# 8. AestheticSceneNetLite (v5.2 Cool Lite Track: MobileNetV3-Large 1000-Class)
# ---------------------------------------------------------------------------
def export_aesthetic_scene_net_lite():
    dst = os.path.join(OUT_DIR, "AestheticSceneNetLite.mlpackage")
    if os.path.exists(dst):
        print(f"[Cache Hit] {dst} already exists, skipping AestheticSceneNetLite export.")
        return

    print("[8/8] Exporting AestheticSceneNetLite (MobileNetV3-Large FP16) CoreML package...")
    weights = torchvision.models.MobileNet_V3_Large_Weights.DEFAULT
    base = torchvision.models.mobilenet_v3_large(weights=weights).eval()
    wrapper = AestheticSceneWrapper(base).eval()

    example_input = torch.rand(1, 3, 224, 224)
    with torch.no_grad():
        traced = torch.jit.trace(wrapper, example_input)

    mlmodel = ct.convert(
        traced,
        inputs=[
            ct.ImageType(
                name="image",
                shape=example_input.shape,
                scale=1.0 / 255.0,
                color_layout=ct.colorlayout.RGB,
            )
        ],
        outputs=[ct.TensorType(name="sceneProbs")],
        compute_precision=ct.precision.FLOAT16,
        minimum_deployment_target=ct.target.iOS16,
    )
    mlmodel.author = "GS Frame Studio"
    mlmodel.short_description = "MobileNetV3-Large Low-Power 1000-Class Scene & Aesthetic Recognizer (FP16)"
    mlmodel.save(dst)
    print(f"[OK] Saved {dst}")


# ---------------------------------------------------------------------------
# 9. YOLO11x (v8.0 Ultra Track: Maximum-Accuracy 80-Class Object Detector)
# ---------------------------------------------------------------------------
def export_yolo11x():
    dst = os.path.join(OUT_DIR, "YOLO11x.mlpackage")
    if os.path.exists(dst):
        print(f"[Cache Hit] {dst} already exists, skipping YOLO11x export.")
        return

    print("[9/12] Exporting YOLO11x FP16 + NMS CoreML package (Ultra Track)...")
    model = YOLO("yolo11x.pt")
    exported_path = str(model.export(format="coreml", nms=True, half=True, imgsz=640))
    if os.path.exists(dst):
        shutil.rmtree(dst)
    shutil.move(exported_path, dst)
    print(f"[OK] Saved {dst}")


# ---------------------------------------------------------------------------
# 10. SubjectReID (v8.0 DINOv2-Small 384-D L2 Visual Appearance Embedder)
# ---------------------------------------------------------------------------
class DINOv2ReIDWrapper(nn.Module):
    def __init__(self, hf_model):
        super().__init__()
        self.model = hf_model

    def forward(self, x):
        # Input x: [1, 3, 224, 224] in [0, 1]
        mean = torch.tensor([0.485, 0.456, 0.406], dtype=x.dtype, device=x.device).view(1, 3, 1, 1)
        std = torch.tensor([0.229, 0.224, 0.225], dtype=x.dtype, device=x.device).view(1, 3, 1, 1)
        normed = (x - mean) / std
        out = self.model(pixel_values=normed, return_dict=False)
        tokens = out[0]  # [1, 1 + 256, 384]
        cls_token = tokens[:, 0, :]
        patch_mean = tokens[:, 1:, :].mean(dim=1)
        # Fuse global semantic CLS token with spatial patch average for robust instance Re-ID
        fused = 0.55 * cls_token + 0.45 * patch_mean
        norm = torch.sqrt(torch.sum(fused * fused, dim=1, keepdim=True) + 1e-8)
        embedding = (fused / norm).squeeze(0)  # [384] unit L2 vector
        return embedding


def export_subject_reid():
    dst = os.path.join(OUT_DIR, "SubjectReID.mlpackage")
    if os.path.exists(dst):
        print(f"[Cache Hit] {dst} already exists, skipping SubjectReID export.")
        return

    print("[10/12] Exporting SubjectReID (DINOv2-Small 384-D FP16) CoreML package...")
    from transformers import AutoModel

    hf_model = AutoModel.from_pretrained(
        "facebook/dinov2-small",
        attn_implementation="eager",
    ).eval()
    wrapper = DINOv2ReIDWrapper(hf_model).eval()

    example_input = torch.rand(1, 3, 224, 224)
    orig_interpolate = F.interpolate

    def _coreml_safe_interpolate(*args, **kwargs):
        if kwargs.get("mode") == "bicubic":
            kwargs["mode"] = "bilinear"
            kwargs.pop("antialias", None)
        return orig_interpolate(*args, **kwargs)

    F.interpolate = _coreml_safe_interpolate
    try:
        with torch.no_grad():
            traced = torch.jit.trace(wrapper, example_input)
    finally:
        F.interpolate = orig_interpolate

    mlmodel = ct.convert(
        traced,
        inputs=[
            ct.ImageType(
                name="image",
                shape=example_input.shape,
                scale=1.0 / 255.0,
                color_layout=ct.colorlayout.RGB,
            )
        ],
        outputs=[ct.TensorType(name="embedding")],
        compute_precision=ct.precision.FLOAT16,
        minimum_deployment_target=ct.target.iOS16,
    )
    mlmodel.author = "GS Frame Studio"
    mlmodel.short_description = "DINOv2-Small 384-D L2 Visual Subject Re-ID Appearance Embedder (FP16)"
    mlmodel.save(dst)
    print(f"[OK] Saved {dst}")


# ---------------------------------------------------------------------------
# 11. DepthAnythingV2Base (v8.0 Ultra 518x518 High-Precision 3D Depth)
# ---------------------------------------------------------------------------
def export_depth_anything_v2_base():
    dst = os.path.join(OUT_DIR, "DepthAnythingV2Base.mlpackage")
    if os.path.exists(dst):
        print(f"[Cache Hit] {dst} already exists, skipping DepthAnythingV2Base export.")
        return

    print("[11/12] Exporting Depth Anything V2 Base 518x518 FP16 CoreML package...")
    from transformers import AutoModelForDepthEstimation

    hf_model = AutoModelForDepthEstimation.from_pretrained(
        "depth-anything/Depth-Anything-V2-Base-hf",
        attn_implementation="eager",
    ).eval()
    wrapper = DepthAnythingV2Wrapper(hf_model).eval()

    # 518 = 37 * 14 (native ViT-14 full resolution for razor-sharp hair/foliage depth edges)
    example_input = torch.rand(1, 3, 518, 518)
    orig_interpolate = F.interpolate

    def _coreml_safe_interpolate(*args, **kwargs):
        if kwargs.get("mode") == "bicubic":
            kwargs["mode"] = "bilinear"
            kwargs.pop("antialias", None)
        return orig_interpolate(*args, **kwargs)

    F.interpolate = _coreml_safe_interpolate
    try:
        with torch.no_grad():
            traced = torch.jit.trace(wrapper, example_input)
    finally:
        F.interpolate = orig_interpolate

    mlmodel = ct.convert(
        traced,
        inputs=[
            ct.ImageType(
                name="image",
                shape=example_input.shape,
                scale=1.0 / 255.0,
                color_layout=ct.colorlayout.RGB,
            )
        ],
        outputs=[ct.TensorType(name="depthMap")],
        compute_precision=ct.precision.FLOAT16,
        minimum_deployment_target=ct.target.iOS16,
    )
    mlmodel.author = "GS Frame Studio"
    mlmodel.short_description = "Depth Anything V2 Base 518x518 High-Precision Monocular 3D Depth (FP16)"
    mlmodel.save(dst)
    print(f"[OK] Saved {dst}")


# ---------------------------------------------------------------------------
# 12. DeepLabV3Ultra (v8.0 Ultra Track: ResNet101 512x512 Semantic Seg)
# ---------------------------------------------------------------------------
def export_deeplabv3_ultra():
    dst = os.path.join(OUT_DIR, "DeepLabV3Ultra.mlpackage")
    if os.path.exists(dst):
        print(f"[Cache Hit] {dst} already exists, skipping DeepLabV3Ultra export.")
        return

    print("[12/12] Exporting DeepLabV3 ResNet101 512x512 FP16 CoreML package (Ultra Track)...")
    weights = torchvision.models.segmentation.DeepLabV3_ResNet101_Weights.DEFAULT
    base = torchvision.models.segmentation.deeplabv3_resnet101(weights=weights).eval()
    wrapper = DeepLabArgmaxWrapper(base).eval()

    example_input = torch.rand(1, 3, 512, 512)
    with torch.no_grad():
        traced = torch.jit.trace(wrapper, example_input)

    mlmodel = ct.convert(
        traced,
        inputs=[
            ct.ImageType(
                name="image",
                shape=example_input.shape,
                scale=1.0 / 255.0,
                color_layout=ct.colorlayout.RGB,
            )
        ],
        outputs=[ct.TensorType(name="semanticPredictions")],
        compute_precision=ct.precision.FLOAT16,
        minimum_deployment_target=ct.target.iOS16,
    )
    mlmodel.author = "GS Frame Studio"
    mlmodel.short_description = "DeepLabV3 ResNet101 512x512 Ultra Semantic Scene Segmentation (FP16)"
    mlmodel.save(dst)
    print(f"[OK] Saved {dst}")


def main():
    export_yolo11m()
    export_deeplabv3()
    export_depth_anything_v2()
    export_aesthetic_scene_net()
    export_darkroom_super_res()
    export_yolo11n()
    export_deeplabv3_lite()
    export_aesthetic_scene_net_lite()
    export_yolo11x()
    export_subject_reid()
    export_depth_anything_v2_base()
    export_deeplabv3_ultra()

    grand_total = 0
    for name in [
        "YOLO11x.mlpackage",
        "YOLO11m.mlpackage",
        "YOLO11n.mlpackage",
        "SubjectReID.mlpackage",
        "DeepLabV3Ultra.mlpackage",
        "DeepLabV3.mlpackage",
        "DeepLabV3Lite.mlpackage",
        "DepthAnythingV2Base.mlpackage",
        "DepthAnythingV2.mlpackage",
        "AestheticSceneNet.mlpackage",
        "AestheticSceneNetLite.mlpackage",
        "DarkroomSuperRes.mlpackage",
    ]:
        p = os.path.join(OUT_DIR, name)
        if not os.path.exists(p):
            continue
        total = 0
        for root, _, files in os.walk(p):
            for f in files:
                total += os.path.getsize(os.path.join(root, f))
        grand_total += total
        print(f"Model bundle: {name:30s} -> {total / (1024 * 1024):6.2f} MB")
    print(f"Total CoreML models size: {grand_total / (1024 * 1024):.2f} MB")


if __name__ == "__main__":
    main()
