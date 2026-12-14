#!/usr/bin/env bash
set -e
git pull

ls -la p1.* p2.* p3.* 2>/dev/null || true

mkdir -p public/assets/hall public/assets/paintings public/assets/ch1 public/assets/ch2 public/assets/ch3

for i in 1 2 3; do
  SRC=""
  for ext in jpg jpeg png webp heic JPG JPEG PNG WEBP HEIC; do
    if [ -f "p${i}.${ext}" ]; then SRC="p${i}.${ext}"; break; fi
  done
  if [ -z "$SRC" ]; then
    echo "ERROR: Missing p${i} file in repo root!"
    ls -la
    exit 1
  fi
  ffmpeg -y -i "$SRC" -vf "scale=1920:1080:force_original_aspect_ratio=decrease,pad=1920:1080:(ow-iw)/2:(oh-ih)/2:black" -q:v 85 "public/assets/paintings/p${i}-full.webp"
  ffmpeg -y -i "public/assets/paintings/p${i}-full.webp" -vf "scale=640:360" -q:v 80 "public/assets/paintings/p${i}-thumb.webp"
done

cp -f public/assets/paintings/p2-full.webp public/assets/hall/painting.webp
cp -f public/assets/paintings/p3-full.webp public/assets/hall/painting-desolation.webp
cp -f public/assets/paintings/p1-full.webp public/assets/paintings/consummation.webp
cp -f public/assets/paintings/p1-thumb.webp public/assets/paintings/consummation-thumb.webp
cp -f public/assets/paintings/p2-full.webp public/assets/paintings/destruction.webp
cp -f public/assets/paintings/p2-thumb.webp public/assets/paintings/destruction-thumb.webp
cp -f public/assets/paintings/p3-full.webp public/assets/paintings/desolation.webp
cp -f public/assets/paintings/p3-thumb.webp public/assets/paintings/desolation-thumb.webp

python3 - << 'PY'
import os, subprocess

chapters = [
    ("ch1", "public/assets/paintings/p1-full.webp", 1.00, 1.14),
    ("ch2", "public/assets/paintings/p2-full.webp", 1.00, 1.15),
    ("ch3", "public/assets/paintings/p3-full.webp", 1.02, 1.16),
]

for ch, img, z_start, z_end in chapters:
    frames_dir = f"/tmp/{ch}_frames"
    os.makedirs(frames_dir, exist_ok=True)
    for f in os.listdir(frames_dir):
        os.remove(os.path.join(frames_dir, f))

    fps = 24
    dur = 10
    total = fps * dur
    expr = f"{z_start}+({z_end}-{z_start})*(on/{max(total-1,1)})"
    vf = f"scale=3840:2160,zoompan=z='{expr}':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d=1:s=1920x1080:fps={fps}"

    subprocess.run([
        "ffmpeg", "-y", "-framerate", str(fps), "-i", img,
        "-vf", vf, "-frames:v", str(total), "-q:v", "4",
        f"{frames_dir}/f_%04d.jpg"
    ], check=True)

    out_bin = f"public/assets/{ch}/{ch}-3d-hd.bin"
    files = sorted([f for f in os.listdir(frames_dir) if f.startswith("f_") and f.endswith(".jpg")])
    with open(out_bin, "wb") as out:
        for fn in files:
            data = open(os.path.join(frames_dir, fn), "rb").read()
            out.write(len(data).to_bytes(4, "little"))
            out.write(data)
    print(f"Generated {out_bin} ({len(files)} frames)")
PY

echo "ALL ASSETS UPDATED SUCCESSFULLY!"
