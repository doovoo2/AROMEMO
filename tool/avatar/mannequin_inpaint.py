"""기준 마네킹의 머리카락·흰 속옷 부분만 ComfyUI로 다시 그립니다.

준비(마스크·확대 그림)는 test/avatar_tools/mannequin_inpaint_test.dart 의 prep 단계가 만듭니다.
ComfyUI 서버가 127.0.0.1:8188 에서 떠 있어야 합니다.

    python mannequin_inpaint.py <작업 폴더> [시드 개수]

결과: <작업 폴더>/results/<이름>_s<시드>.png
"""

import json
import sys
import time
import urllib.parse
import urllib.request
import uuid

SERVER = "http://127.0.0.1:8188"

STYLE = "soft watercolor fashion illustration, delicate thin brown line art, pale warm skin, white background"
NEGATIVE = (
    "hair, hat, cap, bun, ponytail, underwear, bra, shorts, bikini, fabric, cloth, white cloth, "
    "nipples, genitals, text, watermark, blurry, extra limbs, deformed"
)
PROMPTS = {
    # 헤어 결 입히기: 메운 자리(단색 덩어리)에 머리카락 결만 낮은 강도로.
    ("hair", "front"): "soft brown hair strands, fine hair texture, natural hairline, " + STYLE,
    ("hair", "back"): "rear view, back of head, soft brown hair strands, fine hair texture, " + STYLE,
    ("head", "front"): "(bald:1.5), (completely hairless smooth scalp:1.4), shaved head, mannequin head, "
    + STYLE,
    ("head", "back"): "rear view, (back of a bald head:1.5), (smooth hairless scalp:1.4), nape, no face, "
    + STYLE,
    ("body", "front"): "smooth bare skin, featureless fashion mannequin body, soft simple shading, " + STYLE,
    ("body", "back"): "rear view, smooth bare skin, featureless fashion mannequin back, soft simple shading, "
    + STYLE,
}
NEGATIVE_EXTRA = {
    "hair": "bald, scalp, skin, green, olive, flat color block, text, watermark, blurry",
    "head": "(hair:1.6), (dark hair:1.5), bangs, sideburns",
    "back": "(face:1.6), eyes, nose, mouth, lips, front view",
    "body": "(white cloth:1.5), (shorts:1.5), (underwear:1.5), briefs, waistband, seams, glossy, shiny",
}


def _post(path, data, content_type):
    req = urllib.request.Request(SERVER + path, data=data, headers={"Content-Type": content_type})
    with urllib.request.urlopen(req) as res:
        return json.loads(res.read())


def upload(file_path, name):
    boundary = uuid.uuid4().hex
    with open(file_path, "rb") as f:
        body = f.read()
    data = (
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"image\"; filename=\"{name}\"\r\n"
        "Content-Type: image/png\r\n\r\n"
    ).encode() + body + (
        f"\r\n--{boundary}\r\nContent-Disposition: form-data; name=\"overwrite\"\r\n\r\ntrue"
        f"\r\n--{boundary}--\r\n"
    ).encode()
    return _post("/upload/image", data, f"multipart/form-data; boundary={boundary}")["name"]


def graph(image, mask, part, view, seed):
    negative = ", ".join([NEGATIVE, NEGATIVE_EXTRA[part]] + ([NEGATIVE_EXTRA["back"]] if view == "back" else []))
    if part == "hair":
        # 기본 부정어에는 "hair"가 있어서 헤어 작업에는 쓰지 않습니다.
        negative = NEGATIVE_EXTRA["hair"]
    g = {
        "1": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": "sd_xl_base_1.0.safetensors"}},
        "2": {"class_type": "VAELoader", "inputs": {"vae_name": "sdxl_vae_fp16_fix.safetensors"}},
        "3": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["1", 1], "text": PROMPTS[(part, view)]}},
        "4": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["1", 1], "text": negative}},
        "5": {"class_type": "LoadImage", "inputs": {"image": image}},
        "6": {"class_type": "LoadImageMask", "inputs": {"image": mask, "channel": "red"}},
        "7": {"class_type": "INPAINT_MaskedFill", "inputs": {"image": ["5", 0], "mask": ["6", 0], "fill": "telea", "falloff": 0}},
        "12": {"class_type": "VAEDecode", "inputs": {"samples": ["11", 0], "vae": ["2", 0]}},
        "13": {"class_type": "SaveImage", "inputs": {"images": ["12", 0], "filename_prefix": "mq/gen"}},
    }
    sampler = {"seed": seed, "steps": 30, "cfg": 6.0, "sampler_name": "dpmpp_2m_sde", "scheduler": "karras"}
    if part in ("body", "hair") or view == "back" and part == "head":
        # 속옷 자리: 준비 단계에서 이미 주변 피부로 메운 그림이 옵니다. 그 위에, 수채화 결만 살짝 입힙니다(새로 그리지 않음).
        g["8"] = {"class_type": "VAEEncode", "inputs": {"pixels": ["5", 0], "vae": ["2", 0]}}
        g["9"] = {"class_type": "SetLatentNoiseMask", "inputs": {"samples": ["8", 0], "mask": ["6", 0]}}
        g["11"] = {
            "class_type": "KSampler",
            "inputs": {"model": ["1", 0], "positive": ["3", 0], "negative": ["4", 0], "latent_image": ["9", 0],
                       "denoise": {"body": 0.25, "hair": 0.5}.get(part, 0.45), **sampler},
        }
    else:
        g["8"] = {
            "class_type": "INPAINT_VAEEncodeInpaintConditioning",
            "inputs": {"positive": ["3", 0], "negative": ["4", 0], "vae": ["2", 0], "pixels": ["7", 0], "mask": ["6", 0]},
        }
        g["9"] = {
            "class_type": "INPAINT_LoadFooocusInpaint",
            "inputs": {"head": "fooocus_inpaint_head.pth", "patch": "inpaint_v26.fooocus.patch"},
        }
        g["10"] = {"class_type": "INPAINT_ApplyFooocusInpaint", "inputs": {"model": ["1", 0], "patch": ["9", 0], "latent": ["8", 2]}}
        g["11"] = {
            "class_type": "KSampler",
            "inputs": {"model": ["10", 0], "positive": ["8", 0], "negative": ["8", 1], "latent_image": ["8", 3],
                       "denoise": 1.0, **sampler},
        }
    return g


def run(work, seeds):
    import os

    with open(os.path.join(work, "jobs.json"), encoding="utf-8") as f:
        jobs = json.load(f)
    out_dir = os.path.join(work, "results")
    os.makedirs(out_dir, exist_ok=True)
    client = uuid.uuid4().hex
    for job in jobs:
        name = job["name"]
        image = upload(os.path.join(work, name + ".png"), name + ".png")
        mask = upload(os.path.join(work, name + "_mask.png"), name + "_mask.png")
        for seed in seeds:
            prompt_id = _post(
                "/prompt", json.dumps({"prompt": graph(image, mask, job["part"], "back" if job["mannequin"].endswith("back") else "front", seed), "client_id": client}).encode(),
                "application/json",
            )["prompt_id"]
            while True:
                with urllib.request.urlopen(f"{SERVER}/history/{prompt_id}") as res:
                    hist = json.loads(res.read())
                if prompt_id in hist:
                    break
                time.sleep(1)
            status = hist[prompt_id].get("status", {})
            if status.get("status_str") == "error":
                raise SystemExit(f"{name} s{seed}: {json.dumps(status)[:800]}")
            img = hist[prompt_id]["outputs"]["13"]["images"][0]
            query = urllib.parse.urlencode({"filename": img["filename"], "subfolder": img["subfolder"], "type": img["type"]})
            with urllib.request.urlopen(f"{SERVER}/view?{query}") as res:
                data = res.read()
            with open(os.path.join(out_dir, f"{name}_s{seed}.png"), "wb") as f:
                f.write(data)
            print(f"OK {name} s{seed}", flush=True)


if __name__ == "__main__":
    count = int(sys.argv[2]) if len(sys.argv) > 2 else 4
    run(sys.argv[1], [101 + i for i in range(count)])
