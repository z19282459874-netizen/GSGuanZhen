#!/usr/bin/env python3
"""
GS Frame / GS 观帧 v4.0 — Offline CoreML Dual-Engine Model Exporter
Exports:
  1. YOLO11m.mlpackage (FP16 + built-in NMS, 80 COCO classes, ~40 MB)
  2. DeepLabV3.mlpackage (ResNet50 semantic segmentation FP16, ~75 MB)
into GSGuanZhen/Resources/Models/ for Xcode coremlc compilation into the IPA.
"""
import os
import shutil
import sys
import torch
import torch.nn as nn
import torchvision
import coremltools as ct
from ultralytics import YOLO

OUT_DIR = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "GSGuanZhen", "Resources", "Models"
)
os.makedirs(OUT_DIR, exist_ok=True)


def export_yolo11m():
    dst = os.path.join(OUT_DIR, "YOLO11m.mlpackage")
    if os.path.exists(dst):
        print(f"[Cache Hit] {dst} already exists, skipping YOLO11m export.")
        return

    print("[1/2] Exporting YOLO11m FP16 + NMS CoreML package...")
    model = YOLO("yolo11m.pt")
    exported_path = model.export(format="coreml", nms=True, half=True, imgsz=640)
    exported_path = str(exported_path)
    if os.path.exists(dst):
        shutil.rmtree(dst)
    shutil.move(exported_path, dst)
    print(f"[OK] Saved {dst}")


class DeepLabArgmaxWrapper(nn.Module):
    def __init__(self, backbone):
        super().__init__()
        self.backbone = backbone

    def forward(self, x):
        # Normalize ImageNet mean/std inside graph so Vision ImageType scale=1/255 works directly
        mean = torch.tensor([0.485, 0.456, 0.406], dtype=x.dtype, device=x.device).view(1, 3, 1, 1)
        std = torch.tensor([0.229, 0.224, 0.225], dtype=x.dtype, device=x.device).view(1, 3, 1, 1)
        normed = (x - mean) / std
        logits = self.backbone(normed)["out"]
        # Output 2D class index map [H, W] as Int32 for lightweight MLMultiArray parsing on iPhone
        seg = torch.argmax(logits, dim=1).squeeze(0).to(torch.int32)
        return seg


def export_deeplabv3():
    dst = os.path.join(OUT_DIR, "DeepLabV3.mlpackage")
    if os.path.exists(dst):
        print(f"[Cache Hit] {dst} already exists, skipping DeepLabV3 export.")
        return

    print("[2/2] Exporting DeepLabV3 ResNet50 FP16 CoreML package...")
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


def main():
    export_yolo11m()
    export_deeplabv3()
    for name in ["YOLO11m.mlpackage", "DeepLabV3.mlpackage"]:
        p = os.path.join(OUT_DIR, name)
        total = 0
        for root, _, files in os.walk(p):
            for f in files:
                total += os.path.getsize(os.path.join(root, f))
        print(f"Model bundle: {name} -> {total / (1024 * 1024):.2f} MB")


if __name__ == "__main__":
    main()
