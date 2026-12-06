#!/usr/bin/env python3
"""
GS Frame / GS 观帧 v8.2 for Android — Full Flagship Offline ONNX Model Exporter
Exports 7 flagship ONNX models into android/app/src/main/assets/models/:
  1. yolo11x.onnx                (FP16 weights, FP32 I/O, [1,3,640,640] -> [1,84,8400])
  2. yolo11m.onnx                (FP16 weights, FP32 I/O, [1,3,640,640] -> [1,84,8400])
  3. yolo11n.onnx                (FP32, [1,3,640,640] -> [1,84,8400])
  4. depth_anything_v2_base.onnx (FP16 weights, FP32 I/O, [1,3,518,518] -> [1,518,518])
  5. depth_anything_v2_small.onnx(FP16 weights, FP32 I/O, [1,3,392,392] -> [1,392,392])
  6. aesthetic_scene_net.onnx    (EfficientNet-V2-M FP16, [1,3,224,224] -> [1,1000])
  7. realesrgan_x2.onnx          (Real-ESRGAN x2plus FP16, [1,3,256,256] -> [1,3,512,512])
"""
import os
import shutil
import sys
import urllib.request
import onnx
import torch
import torch.nn as nn
import torch.nn.functional as F
import torchvision
from onnxconverter_common import float16
from transformers import AutoModelForDepthEstimation
from ultralytics import YOLO

OUT_DIR = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "android", "app", "src", "main", "assets", "models"
)
os.makedirs(OUT_DIR, exist_ok=True)


def convert_to_fp16_keep_io(src_path: str, dst_path: str):
    model = onnx.load(src_path)
    model_fp16 = float16.convert_float_to_float16(
        model,
        keep_io_types=True,
        disable_shape_infer=True,
    )
    onnx.save(model_fp16, dst_path)
    if os.path.abspath(src_path) != os.path.abspath(dst_path) and os.path.exists(src_path):
        os.remove(src_path)


def export_yolo(variant: str, use_fp16: bool):
    dst = os.path.join(OUT_DIR, f"{variant}.onnx")
    if os.path.exists(dst):
        print(f"[Cache Hit] {dst}")
        return
    print(f"[Export] {variant} -> {dst} (fp16={use_fp16})")
    model = YOLO(f"{variant}.pt")
    raw_onnx = str(model.export(format="onnx", opset=17, imgsz=640, simplify=False, dynamic=False))
    if use_fp16:
        convert_to_fp16_keep_io(raw_onnx, dst)
    else:
        shutil.move(raw_onnx, dst)
    print(f"[OK] {dst} ({os.path.getsize(dst) / (1024 * 1024):.1f} MB)")


class DepthAnythingWrapper(nn.Module):
    def __init__(self, hf_model):
        super().__init__()
        self.model = hf_model

    def forward(self, x):
        mean = torch.tensor([0.485, 0.456, 0.406], dtype=x.dtype, device=x.device).view(1, 3, 1, 1)
        std = torch.tensor([0.229, 0.224, 0.225], dtype=x.dtype, device=x.device).view(1, 3, 1, 1)
        normed = (x - mean) / std
        out = self.model(pixel_values=normed)
        depth = out.predicted_depth
        d_min = depth.amin(dim=(1, 2), keepdim=True)
        d_max = depth.amax(dim=(1, 2), keepdim=True)
        return (depth - d_min) / (d_max - d_min + 1e-6)


def _eager_sdpa(query, key, value, attn_mask=None, dropout_p=0.0, is_causal=False, scale=None):
    L, S = query.size(-2), key.size(-2)
    scale_factor = (1.0 / (query.size(-1) ** 0.5)) if scale is None else scale
    attn_weight = torch.matmul(query, key.transpose(-2, -1)) * scale_factor
    if attn_mask is not None:
        attn_weight = attn_weight + attn_mask
    attn_weight = torch.softmax(attn_weight, dim=-1)
    return torch.matmul(attn_weight, value)


def export_depth_anything(hf_id: str, filename: str, size: int):
    dst = os.path.join(OUT_DIR, filename)
    if os.path.exists(dst):
        print(f"[Cache Hit] {dst}")
        return
    print(f"[Export] {hf_id} ({size}x{size}) -> {dst}")
    hf_model = AutoModelForDepthEstimation.from_pretrained(hf_id, attn_implementation="eager").eval()
    wrapper = DepthAnythingWrapper(hf_model).eval()
    dummy = torch.rand(1, 3, size, size)
    tmp = dst + ".fp32.onnx"
    orig_sdpa = F.scaled_dot_product_attention
    F.scaled_dot_product_attention = _eager_sdpa
    try:
        with torch.no_grad():
            torch.onnx.export(
                wrapper,
                dummy,
                tmp,
                input_names=["image"],
                output_names=["depth"],
                opset_version=17,
                do_constant_folding=True,
            )
    finally:
        F.scaled_dot_product_attention = orig_sdpa
    convert_to_fp16_keep_io(tmp, dst)
    print(f"[OK] {dst} ({os.path.getsize(dst) / (1024 * 1024):.1f} MB)")


class AestheticSceneWrapper(nn.Module):
    def __init__(self, backbone):
        super().__init__()
        self.backbone = backbone

    def forward(self, x):
        mean = torch.tensor([0.485, 0.456, 0.406], dtype=x.dtype, device=x.device).view(1, 3, 1, 1)
        std = torch.tensor([0.229, 0.224, 0.225], dtype=x.dtype, device=x.device).view(1, 3, 1, 1)
        logits = self.backbone((x - mean) / std)
        return F.softmax(logits, dim=1)


def export_aesthetic_net():
    dst = os.path.join(OUT_DIR, "aesthetic_scene_net.onnx")
    if os.path.exists(dst):
        print(f"[Cache Hit] {dst}")
        return
    print(f"[Export] EfficientNet-V2-M -> {dst}")
    weights = torchvision.models.EfficientNet_V2_M_Weights.DEFAULT
    base = torchvision.models.efficientnet_v2_m(weights=weights).eval()
    wrapper = AestheticSceneWrapper(base).eval()
    dummy = torch.rand(1, 3, 224, 224)
    tmp = dst + ".fp32.onnx"
    with torch.no_grad():
        torch.onnx.export(
            wrapper,
            dummy,
            tmp,
            input_names=["image"],
            output_names=["sceneProbs"],
            opset_version=17,
            do_constant_folding=True,
        )
    convert_to_fp16_keep_io(tmp, dst)
    print(f"[OK] {dst} ({os.path.getsize(dst) / (1024 * 1024):.1f} MB)")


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
    def __init__(self, num_in_ch=3, num_out_ch=3, num_feat=64, num_block=23, num_grow_ch=32):
        super().__init__()
        self.conv_first = nn.Conv2d(num_in_ch * 4, num_feat, 3, 1, 1)
        self.body = nn.Sequential(*[RRDB(num_feat=num_feat, num_grow_ch=num_grow_ch) for _ in range(num_block)])
        self.conv_body = nn.Conv2d(num_feat, num_feat, 3, 1, 1)
        self.conv_up1 = nn.Conv2d(num_feat, num_feat, 3, 1, 1)
        self.conv_up2 = nn.Conv2d(num_feat, num_feat, 3, 1, 1)
        self.conv_hr = nn.Conv2d(num_feat, num_feat, 3, 1, 1)
        self.conv_last = nn.Conv2d(num_feat, num_out_ch, 3, 1, 1)
        self.lrelu = nn.LeakyReLU(negative_slope=0.2, inplace=True)

    def forward(self, x):
        b, c, h, w = x.shape
        feat_in = x.view(b, c, h // 2, 2, w // 2, 2).permute(0, 1, 3, 5, 2, 4).reshape(b, c * 4, h // 2, w // 2)
        feat = self.conv_first(feat_in)
        body_feat = self.conv_body(self.body(feat))
        feat = feat + body_feat
        feat = self.lrelu(self.conv_up1(F.interpolate(feat, scale_factor=2.0, mode="nearest")))
        feat = self.lrelu(self.conv_up2(F.interpolate(feat, scale_factor=2.0, mode="nearest")))
        out = self.conv_last(self.lrelu(self.conv_hr(feat)))
        return torch.clamp(out, 0.0, 1.0)


def export_realesrgan():
    dst = os.path.join(OUT_DIR, "realesrgan_x2.onnx")
    if os.path.exists(dst):
        print(f"[Cache Hit] {dst}")
        return
    print(f"[Export] Real-ESRGAN x2plus -> {dst}")
    weights_path = os.path.join(OUT_DIR, "_realesrgan_x2plus.pth")
    if not os.path.exists(weights_path):
        url = "https://github.com/xinntao/Real-ESRGAN/releases/download/v0.2.1/RealESRGAN_x2plus.pth"
        urllib.request.urlretrieve(url, weights_path)
    ckpt = torch.load(weights_path, map_location="cpu")
    state_dict = ckpt.get("params_ema", ckpt.get("params", ckpt))
    net = RealESRGANx2Net().eval()
    net.load_state_dict(state_dict, strict=True)
    dummy = torch.rand(1, 3, 256, 256)
    tmp = dst + ".fp32.onnx"
    with torch.no_grad():
        torch.onnx.export(
            net,
            dummy,
            tmp,
            input_names=["image"],
            output_names=["enhanced"],
            opset_version=17,
            do_constant_folding=True,
        )
    convert_to_fp16_keep_io(tmp, dst)
    if os.path.exists(weights_path):
        os.remove(weights_path)
    print(f"[OK] {dst} ({os.path.getsize(dst) / (1024 * 1024):.1f} MB)")


def main():
    export_yolo("yolo11n", use_fp16=False)
    export_yolo("yolo11m", use_fp16=True)
    export_yolo("yolo11x", use_fp16=True)
    export_depth_anything("depth-anything/Depth-Anything-V2-Small-hf", "depth_anything_v2_small.onnx", 392)
    export_depth_anything("depth-anything/Depth-Anything-V2-Base-hf", "depth_anything_v2_base.onnx", 518)
    export_aesthetic_net()
    export_realesrgan()
    total_mb = sum(
        os.path.getsize(os.path.join(OUT_DIR, f))
        for f in os.listdir(OUT_DIR)
        if f.endswith(".onnx")
    ) / (1024 * 1024)
    print(f"=== Android ONNX Flagship Suite Ready: {total_mb:.1f} MB in {OUT_DIR} ===")


if __name__ == "__main__":
    main()
