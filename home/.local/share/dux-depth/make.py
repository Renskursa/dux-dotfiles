#!/usr/bin/env -S uv run --quiet --script
# /// script
# requires-python = ">=3.12,<3.13"
# dependencies = ["torch==2.11.0", "torchvision==0.26.0", "transformers==4.57.6", "timm==1.0.32", "einops==0.8.2", "kornia==0.9.2",
#                 "huggingface_hub==0.36.2", "safetensors==0.8.0", "pillow==13.0.0", "numpy==2.5.5", "opencv-python-headless==5.1.0.95",
#                 "pymatting==1.1.16"]
# [[tool.uv.index]]
# name = "torch"
# url = "https://download.pytorch.org/whl/cu128"
# explicit = true
# [tool.uv.sources]
# torch = { index = "torch" }
# torchvision = { index = "torch" }
# ///
"""Splits a wallpaper into layers: whatever stands in front, each with its own movement, the wall behind it,
its light, and the skyline: all that stands before the sky.
Run by dux-depth:  make.py picture folder [flat]     (flat: nobody in front, only the light)

Runs on the graphics card (about 6 GB of its memory, under a minute), or in a few minutes on the processor.
Ends with 65 if the picture cannot be read, and with 75 if it is worth another try later.
Five models, about 2 GB, are downloaded to ~/.local/share/dux-depth/models the first time:
  Depth Anything V2      how near everything is: says where to look, and judges what was found
  BiRefNet               the solid shape of what stands there
  BiRefNet HR matting    the same with soft edges
  ViTMatte               every edge again in full resolution, down to single hairs
  LaMa                   the wall behind
"""
import hashlib, io, json, os, shutil, subprocess, sys, time, urllib.request, warnings
warnings.filterwarnings('ignore')
import cv2
import numpy as np
from PIL import Image
Image.MAX_IMAGE_PIXELS = None

source, folder = sys.argv[1:3]
flat = sys.argv[3:] == ['flat']
MODELS_AT = os.path.expanduser('~/.local/share/dux-depth/models')

def opened(path):
    """The picture as Dux shows it, in whatever format"""
    try:
        found = Image.open(path)
        found.load()
    except OSError:
        # JPEG XL, HEIF, SVG and EXR
        for command in (['magick', path + '[0]', '-depth', '8', 'png:-'],
                        ['ffmpeg', '-v', 'error', '-noautorotate', '-i', path, '-frames:v', '1', '-f', 'image2pipe', '-c:v', 'png', '-']):
            made = subprocess.run(command, capture_output=True).stdout if shutil.which(command[0]) else b''
            if made:
                found = Image.open(io.BytesIO(made))
                break
        else:
            print('Cannot read', path)
            sys.exit(65)
    if found.mode.startswith('I'):  # 16 bits of grey
        found = Image.fromarray((np.asarray(found) >> 8).astype(np.uint8))
    seen = found.convert('RGBA')
    return Image.alpha_composite(Image.new('RGBA', seen.size, 'black'), seen).convert('RGB')

about = os.stat(source)
picture = opened(source)
native = picture.size
# As sharp as a 4K screen can show it. Of panoramas and upright pictures a screen shows a part, so they stay larger.
W, H = native
scale = min(1, max(3840 / W, 2160 / H), (24e6 / (W * H)) ** 0.5)
if scale < 1:
    picture = picture.resize((round(W * scale), round(H * scale)), Image.LANCZOS)
image = np.asarray(picture)
H, W = image.shape[:2]
unit = min(W / 3840, H / 2160)  # the distances below are for a 4K picture
k = max(960 / W, 540 / H)  # what stands where is decided on a small copy
w, h = round(W * k), round(H * k)
SCREENFUL = 960 * 540

import torch  # takes a while, so only for pictures that can be read

# === Models ===
# Fixed versions, so what was looked through once is what runs.
MODELS = {
    'depth': ('depth-anything/Depth-Anything-V2-Small-hf', '5426e4f0f36572d16453bbda7a8389317b1bef99'),
    'solid': ('ZhengPeng7/BiRefNet', 'ee8863f3d5a45cee9a24359528309b5b8b8ced06'),
    'soft': ('ZhengPeng7/BiRefNet_HR-matting', '235c7cfcaf922db398d9ef61365f7709dea159f0'),
    'hair': ('hustvl/vitmatte-base-composition-1k', 'bf486d01a7d9e3dbcc8400f7942835caf0eaf76e'),
}
LAMA = ('https://github.com/enesmsahin/simple-lama-inpainting/releases/download/v0.1.0/big-lama.pt',
        '7ba7aa7ac37a4d41fdbbeba3a2af7ead18058552997e3a3cd1a3b2210c9e6b4c')

def fetched(which):
    repo, revision = MODELS[which]
    where = f"{MODELS_AT}/{repo.split('/')[1]}"
    if not os.path.exists(where + '/complete'):
        from huggingface_hub import snapshot_download
        print('Downloading', repo)
        snapshot_download(repo, revision=revision, local_dir=where, allow_patterns=['*.json', '*.safetensors', 'pytorch_model.bin', 'birefnet.py', 'BiRefNet_config.py'])
        open(where + '/complete', 'w').close()
    return where

def lama_file():
    where = MODELS_AT + '/big-lama.pt'
    if not os.path.exists(where):
        print('Downloading LaMa')
        os.makedirs(MODELS_AT, exist_ok=True)
        urllib.request.urlretrieve(LAMA[0], where + '.part')
        with open(where + '.part', 'rb') as f:
            if hashlib.file_digest(f, 'sha256').hexdigest() != LAMA[1]:
                sys.exit('LaMa arrived damaged')
        os.rename(where + '.part', where)
    return where

def on_best_device(work):
    """work(device, number type) on the graphics card, or on the processor of a computer without one"""
    if not torch.cuda.is_available():
        return work('cpu', torch.float32)
    try:
        return work('cuda', torch.float16)
    except torch.OutOfMemoryError:
        if torch.cuda.mem_get_info()[1] > 7e9:
            print('Not enough free graphics memory right now')
            sys.exit(75)
    finally:
        torch.cuda.empty_cache()
    return work('cpu', torch.float32)  # this step is too much for a small card

def disc(radius):
    r = max(1, round(radius))
    return cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * r + 1, 2 * r + 1))

# === What stands in front ===
def nearness():
    from transformers import AutoImageProcessor, AutoModelForDepthEstimation
    where = fetched('depth')
    def work(device, kind):
        model = AutoModelForDepthEstimation.from_pretrained(where).to(device).eval()
        given = AutoImageProcessor.from_pretrained(where)(images=picture, return_tensors='pt').to(device)
        with torch.inference_mode():
            return model(**given).predicted_depth[0].float().cpu().numpy()
    near = cv2.resize(on_best_device(work), (w, h))
    return (near - near.min()) / (np.ptp(near) + 1e-6)

def looker(which, device, kind):
    """A function that outlines whatever stands out in a part of the picture, 0 to 1"""
    from transformers import AutoModelForImageSegmentation
    model = AutoModelForImageSegmentation.from_pretrained(fetched(which), trust_remote_code=True, dtype=kind).to(device).eval()
    mean, spread = (torch.tensor(v, device=device).view(3, 1, 1) for v in ([0.485, 0.456, 0.406], [0.229, 0.224, 0.225]))
    side = 1024 if which == 'solid' else 2048
    def look(x, y, width, height):
        part = np.array(picture.crop((x, y, x + width, y + height)).resize((side, side), Image.LANCZOS))
        tensor = (torch.from_numpy(part).to(device).permute(2, 0, 1) / 255 - mean) / spread
        with torch.inference_mode():
            seen = model(tensor[None].to(kind))[-1].sigmoid()[0, 0].float().cpu().numpy()
        return cv2.resize(seen, (width, height), interpolation=cv2.INTER_CUBIC).clip(0, 1)
    return look

def around(x, y, width, height, margin):
    """A box of the small copy with some room around it, in pixels of the picture"""
    m = margin * max(width, height)
    x0, y0, x1, y1 = max(0, x - m), max(0, y - m), min(w, x + width + m), min(h, y + height + m)
    k = W / w
    return round(x0 * k), round(y0 * k), min(W, round(x1 * k)) - round(x0 * k), min(H, round(y1 * k)) - round(y0 * k)

def blobs(mask, least):
    count, labels, boxes, _ = cv2.connectedComponentsWithStats(mask.astype(np.uint8))
    return [(labels == i, boxes[i][:4]) for i in range(1, count) if boxes[i][4] > least * SCREENFUL]

def step(shape, near):
    """How much nearer a shape is than what is right beside it, along its outline: (outline, step)"""
    u = shape.astype(np.uint8)
    inside = shape & (cv2.erode(u, disc(12), borderValue=1) == 0)
    outside = (cv2.dilate(u, disc(12)) > 0) & (cv2.dilate(u, disc(3)) == 0)
    def beside(where):
        return cv2.blur(near * where, (31, 31)) / np.maximum(cv2.blur(where.astype(np.float32), (31, 31)), 1e-3)
    return cv2.dilate(u, disc(1)) > u, beside(inside) - beside(outside)

def subjects(near):
    """[(shape on the small copy, how it moves)]"""
    boxes = [(0, 0, W, H)]
    # A look is square, which would squash a panorama or a very tall picture; those are looked at part by part.
    short = min(W, H)
    if max(W, H) > 2.4 * short:
        size = round(1.8 * short)
        for at in np.linspace(0, max(W, H) - size, 1 + int(np.ceil(2 * (max(W, H) - size) / size))).astype(int).tolist():
            boxes.append((at, 0, size, H) if W > H else (0, at, W, size))
    for level in (0.15, 0.3, 0.45, 0.6, 0.75):
        boxes += [around(*box, 0.15) for shape, box in blobs(near > level, 0.004) if shape.mean() < 0.5 and box[2] < 0.8 * w]
    def work(device, kind):
        look, found = looker('solid', device, kind), []
        for x, y, width, height in dict.fromkeys(boxes):
            seen = np.zeros((H, W), np.float32)
            seen[y:y + height, x:x + width] = look(x, y, width, height)
            seen = cv2.resize(seen, (w, h), interpolation=cv2.INTER_AREA)
            left, top, right, bottom = (round(v * w / W) for v in (x, y, x + width, y + height))
            for shape, _ in blobs(seen > 0.5, 0.003):
                outline, nearer = step(shape, near)
                # A shape that ends where the look ended was cut off by it.
                cut = sum(int(line.sum()) for line, inner in ((shape[:, left], left > 0), (shape[top], top > 0),
                          (shape[:, min(right, w) - 1], right < w - 1), (shape[min(bottom, h) - 1], bottom < h - 1)) if inner)
                if cut < 0.08 * outline.sum() and np.median(nearer[outline]) > 0.05 and (nearer[outline] > 0.03).mean() > 0.6 and (seen[shape] > 0.9).mean() > 0.7:
                    found.append(shape)
        return found
    together = np.any(on_best_device(work) or [np.zeros((h, w), bool)], 0)
    result = []
    for shape, (x, y, width, height) in blobs(together, 0.003):
        # Whoever has something just as near right below them stands on it.
        low = min(h - 1, y + height + 8)
        foot = shape[max(0, y + height - 6)]
        if x <= 2 or x + width >= w - 2:
            moves = [0, 0]  # it would come loose from the edge of the picture
        elif y + height >= h - 2 or np.median(near[y + height - 8][foot] - near[low][foot]) < 0.03:
            moves = [0.4, 0]
        else:
            moves = [1, 1]
        result.append((shape, moves))
    return result

def refine(trimap):
    """Every undecided edge again, in tiles at full resolution and enlarged, averaged."""
    from transformers import VitMatteForImageMatting, VitMatteImageProcessor
    where = fetched('hair')
    def work(device, kind):
        prepare = VitMatteImageProcessor.from_pretrained(where)
        model = VitMatteForImageMatting.from_pretrained(where, dtype=kind).to(device).eval()
        total, weight = np.zeros((H, W), np.float32), np.full((H, W), 1e-6, np.float32)
        for zoom in (1, 1.5) if device == 'cuda' else (1,):
            side = round(1024 / zoom); step = side * 3 // 4
            for y in sorted({min(v, max(0, H - side)) for v in range(0, H, step)}):
                for x in sorted({min(v, max(0, W - side)) for v in range(0, W, step)}):
                    three = trimap[y:y + side, x:x + side]
                    if not (three == 128).any():
                        continue
                    h, w = three.shape
                    size = (round(w * zoom), round(h * zoom))
                    given = prepare(images=picture.crop((x, y, x + w, y + h)).resize(size, Image.LANCZOS),
                                    trimaps=Image.fromarray(three).resize(size, Image.NEAREST), return_tensors='pt')
                    with torch.inference_mode():
                        out = model(given['pixel_values'].to(device, kind)).alphas[0, 0].float().cpu().numpy()[:size[1], :size[0]]
                    out = cv2.resize(out, (w, h), interpolation=cv2.INTER_AREA)
                    # Tiles count less towards their edges.
                    fade = np.minimum(np.minimum.outer(np.arange(h), np.full(w, w)), np.minimum(np.arange(h)[::-1, None], np.minimum(np.arange(w), np.arange(w)[::-1])[None]))
                    fade = np.clip((fade + 1) / 96, 0.01, 1).astype(np.float32)
                    total[y:y + h, x:x + w] += out * fade
                    weight[y:y + h, x:x + w] += fade
        return total / weight
    return on_best_device(work)

def cut_out(shapes):
    """How much of every pixel belongs to what stands in front"""
    solid = cv2.resize(np.any(shapes, 0).astype(np.float32), (W, H), interpolation=cv2.INTER_CUBIC)
    close = cv2.dilate((solid > 0.5).astype(np.uint8), disc(45 * unit))
    def work(device, kind):
        look, soft = looker('soft', device, kind), np.zeros((H, W), np.float32)
        for shape in shapes:
            x, y, width, height = around(*cv2.boundingRect(shape.astype(np.uint8)), 0.12)
            soft[y:y + height, x:x + width] = np.maximum(soft[y:y + height, x:x + width], look(x, y, width, height))
        return soft * close
    soft = on_best_device(work)
    sure = cv2.erode((soft > 0.95).astype(np.uint8), disc(12 * unit))
    # Dark clothes on a dark wall look half transparent to the soft one; well inside the solid shape they are not.
    sure |= cv2.erode((solid > 0.5).astype(np.uint8), disc(45 * unit))
    maybe = cv2.dilate(((soft > 0.1) | (solid > 0.5)).astype(np.uint8), disc(25 * unit))
    trimap = np.where(sure > 0, 255, np.where(maybe > 0, 128, 0)).astype(np.uint8)
    alpha = np.where(trimap == 128, refine(trimap), trimap / 255).clip(0, 1)
    return np.where(alpha < 0.02, 0, np.where(alpha > 0.98, 1, alpha)).astype(np.float32)

def skyline(near):
    """How much of every pixel stands before the sky, such as mountains or houses, or None without a sky"""
    _, labels = cv2.connectedComponents((near < 0.004).astype(np.uint8))
    sky = np.isin(labels, np.setdiff1d(labels[:3], labels[near >= 0.004]))
    if not 0.08 < sky.mean() < 0.9 or sky[-3:].mean() > 0.2:
        return None
    sky = cv2.resize(sky.astype(np.float32), (W, H), interpolation=cv2.INTER_CUBIC)
    trimap = np.full((H, W), 128, np.uint8)
    trimap[cv2.erode((sky < 0.5).astype(np.uint8), disc(30 * unit), borderValue=1) > 0] = 255
    trimap[cv2.erode((sky > 0.5).astype(np.uint8), disc(30 * unit), borderValue=1) > 0] = 0
    return np.where(trimap == 128, refine(trimap), trimap / 255).clip(0, 1).astype(np.float32)

# === The layers ===
def smooth(low, high, v):
    v = np.clip((v - low) / (high - low), 0, 1)
    return v * v * (3 - 2 * v)

def empty_wall(alpha):
    """The picture without what stands in front"""
    hole = cv2.dilate((alpha > 0.02).astype(np.uint8), disc(9 * unit))
    if not hole.any():
        return image
    size = W // 2 // 8 * 8, H // 2 // 8 * 8
    small = np.array(picture.resize(size, Image.LANCZOS), np.float32) / 255
    mask = (cv2.resize(hole, size, interpolation=cv2.INTER_AREA) > 0).astype(np.float32)
    def work(device, kind):
        model = torch.jit.load(lama_file(), map_location=device).eval()
        with torch.inference_mode():
            out = model(torch.from_numpy(small).permute(2, 0, 1)[None].to(device), torch.from_numpy(mask)[None, None].to(device))
        return out[0].permute(1, 2, 0).float().cpu().numpy().clip(0, 1)
    filled = cv2.resize(on_best_device(work), (W, H), interpolation=cv2.INTER_CUBIC) * 255
    mix = cv2.GaussianBlur(hole.astype(np.float32), (0, 0), 1.5 * unit)[..., None]
    mix = np.maximum(mix, cv2.erode(hole, disc(3 * unit))[..., None])
    return (image * (1 - mix) + filled * mix).clip(0, 255).astype(np.uint8)

def light_of(alpha):
    """What shines in the picture, or None: small and bright in a dark picture. A white cloud or owl is no lamp."""
    f = image.astype(np.float32) / 255
    top, low = f.max(2), f.min(2)
    hue = cv2.cvtColor(image, cv2.COLOR_RGB2HSV)[..., 0].astype(np.int32)
    strong = (top > 0.8) & (top - low > 0.35)
    main = int(np.argmax(np.bincount(hue[strong], minlength=180))) if strong.sum() > 500 else None
    def shining(rgb):
        top, low = rgb.max(2), rgb.min(2)
        own = 1.0
        if main is not None:
            hue = cv2.cvtColor(rgb, cv2.COLOR_RGB2HSV)[..., 0] / 2
            off = np.minimum(np.abs(hue - main), 180 - np.abs(hue - main))
            own = np.where(top - low < 0.25, 1.0, smooth(28, 12, off))
        return smooth(0.58, 1.0, top) * own, (smooth(0.75, 0.97, low) + 0.9 * smooth(0.86, 1.0, top) * own).clip(0, 1)
    core = shining(f)[1].astype(np.float32)
    print(f'light: {core.mean():.4f} of the picture, which is {np.median(top):.2f} bright')
    if not 0.0002 < core.mean() < 0.08 or np.median(top) > 0.45:
        return None
    halo = sum(cv2.GaussianBlur(core, (0, 0), s * unit) * k for s, k in ((14, 0.5), (60, 0.45), (170, 0.4)))
    tint = np.array(cv2.cvtColor(np.uint8([[[main or 0, 0 if main is None else 150, 255]]]), cv2.COLOR_HSV2RGB)[0, 0], np.float32) / 255
    def lit(rgb):
        """The picture with its lamps brighter and with a halo, as (colour, how much of it)"""
        rgb = rgb.astype(np.float32) / 255
        bright = 1 - (1 - rgb) ** (1 + 1.1 * shining(rgb)[0][..., None])
        bright = 1 - (1 - bright) * (1 - halo[..., None].clip(0, 1) * tint * 0.55)
        strength = ((bright - rgb).max(2) / 0.28).clip(0, 1)
        return (rgb + (bright - rgb) / np.maximum(strength, 1e-3)[..., None]) * 255, strength
    # The middle of the brightest part, on the wall if it shines there.
    weight = core * (1 - alpha) if (core * (1 - alpha)).sum() > 0.2 * core.sum() else core
    at = [float((weight.sum(axis) * np.arange(n)).sum() / weight.sum()) / n for axis, n in ((0, W), (1, H))]
    return lit, at, '#%02x%02x%02x' % tuple(int(v * 255) for v in tint)

at = str(int(time.time()))  # a new folder every time, or Dux would go on showing the layers it has already read

def save(file, rgb, a=None, **options):
    if a is not None:
        rgb = np.dstack([rgb, a * 255])
    Image.fromarray(np.clip(np.round(rgb), 0, 255).astype(np.uint8)).save(f'{folder}/{at}/{file}', **options)

def main():
    from pymatting import estimate_foreground_ml
    os.makedirs(f'{folder}/{at}')
    near = None if flat else nearness()
    found = [] if flat else subjects(near)
    far = None if flat else skyline(near)
    if far is not None:  # only ever a mask
        Image.fromarray(np.dstack([np.full((H, W), 255, np.uint8), np.uint8(far * 255)])).save(f'{folder}/{at}/far.png')
    alpha = cut_out([shape for shape, _ in found]) if found else np.zeros((H, W), np.float32)
    wall = empty_wall(alpha)
    save('wall.jpg', wall, quality=92)
    # What a card shows behind itself: only wall, or those in front would shine through their own backs.
    glass = cv2.resize(wall, (W // 8, H // 8), interpolation=cv2.INTER_AREA)
    save('glass.jpg', cv2.GaussianBlur(glass, (0, 0), 5, borderType=cv2.BORDER_REPLICATE), quality=95)
    light = light_of(alpha)
    if light:
        lit, strength = light[0](wall)
        rgb = wall.astype(np.float32)
        save('light.jpg', rgb + (lit - rgb) * strength[..., None], quality=92)

    listed = []
    if found:
        # Half of a fine hair's colour is the wall behind it. Without that it can stand in front of anything.
        pure = estimate_foreground_ml(image / 255.0, alpha.astype(np.float64)).clip(0, 1) * 255
        front = np.where(alpha[..., None] > 0.995, image, pure).astype(np.float32)
        color, strength = light[0](front) if light else (None, None)
        # Every pixel goes to whom it is closest to.
        closest = np.argmin([cv2.distanceTransform((~shape).astype(np.uint8), cv2.DIST_L2, 5) for shape, _ in found], 0)
        for i, (_, moves) in enumerate(found):
            own = alpha * (cv2.resize(closest.astype(np.uint8), (W, H), interpolation=cv2.INTER_NEAREST) == i)
            x, y, width, height = cv2.boundingRect((own > 0).astype(np.uint8))
            part = np.s_[y:y + height, x:x + width]
            save(f'{i}.png', front[part], own[part])
            if light:
                save(f'{i}-light.png', color[part], (strength * own)[part])
            listed.append({'box': [x / W, y / H, width / W, height / H], 'moves': moves})
    # For dux-layout and the cards: how full of them each part of the picture is, and how bright the wall, 0 to 9.
    def grid(values):
        return [''.join(str(min(9, int(v * 10))) for v in row) for row in cv2.resize(values, (48, 27), interpolation=cv2.INTER_AREA)]
    with open(folder + '/scene.json.new', 'w') as f:
        json.dump({'width': W, 'height': H, 'native': native, 'source': [about.st_size, int(about.st_mtime)], 'at': at, 'light': light and light[1], 'color': light[2] if light else '#ffffff', 'subjects': listed, 'far': far is not None,
                   'cover': grid(alpha), 'tone': grid(cv2.cvtColor(wall, cv2.COLOR_RGB2GRAY) / 255)}, f)
    os.replace(folder + '/scene.json.new', folder + '/scene.json')
    for old in os.listdir(folder):
        if old.isdigit() and old != at:
            shutil.rmtree(f'{folder}/{old}')
    print(f'{len(found)} in front:', [s['moves'] for s in listed])

main()
