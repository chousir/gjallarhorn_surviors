"""下載 Tripo 生成的模型與預覽圖，並列出 GLB 的面數與貼圖。

用法：把 tripo_get_model_asset 回傳的 JSON 從 stdin 餵進來
    python -I tools/tripo/fetch_model.py <輸出資料夾> < asset.json

- 簽名網址只從 stdin 讀，不印出、不寫進任何檔案。
- 輸出：model.glb、preview.webp、preview.png（有預覽圖時）、glb_stats.json。
- 用標準函式庫的 urllib（HTTP/1.1）；Pillow 只用來把預覽圖轉成 PNG。
"""

import json
import pathlib
import struct
import sys
import urllib.request

TIMEOUT_S = 300


def download(url: str, dest: pathlib.Path) -> int:
    req = urllib.request.Request(url, headers={"User-Agent": "asset-pipeline"})
    with urllib.request.urlopen(req, timeout=TIMEOUT_S) as resp, open(dest, "wb") as f:
        total = 0
        while True:
            chunk = resp.read(1 << 20)
            if not chunk:
                break
            f.write(chunk)
            total += len(chunk)
    return total


def glb_stats(path: pathlib.Path) -> dict:
    data = path.read_bytes()
    json_len = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20 : 20 + json_len])
    acc = doc.get("accessors", [])
    meshes = []
    for m in doc.get("meshes", []):
        tris = 0
        verts = 0
        for p in m.get("primitives", []):
            if "indices" in p:
                tris += acc[p["indices"]]["count"] // 3
            verts += acc[p["attributes"]["POSITION"]]["count"]
        meshes.append({"name": m.get("name", ""), "tris": tris, "verts": verts})
    images = [{"name": i.get("name", ""), "mime": i.get("mimeType", "")} for i in doc.get("images", [])]
    materials = []
    for mat in doc.get("materials", []):
        pbr = mat.get("pbrMetallicRoughness", {})
        materials.append(
            {
                "name": mat.get("name", ""),
                "base_color": "baseColorTexture" in pbr,
                "metal_rough": "metallicRoughnessTexture" in pbr,
                "normal": "normalTexture" in mat,
            }
        )
    return {
        "bytes": len(data),
        "extensions_required": doc.get("extensionsRequired", []),
        "meshes": meshes,
        "tris_total": sum(m["tris"] for m in meshes),
        "materials": materials,
        "images": images,
    }


def main() -> int:
    if len(sys.argv) != 2:
        print("用法：fetch_model.py <輸出資料夾> < asset.json", file=sys.stderr)
        return 2
    out = pathlib.Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    payload = json.loads(sys.stdin.read())
    model = payload.get("model", payload)
    size = download(model["model_url"], out / "model.glb")
    print(f"model.glb {size} bytes")
    if model.get("image_url"):
        download(model["image_url"], out / "preview.webp")
        try:
            from PIL import Image

            Image.open(out / "preview.webp").save(out / "preview.png")
        except ImportError:
            pass
    stats = glb_stats(out / "model.glb")
    stats["model_id"] = model.get("model_id", "")
    (out / "glb_stats.json").write_text(json.dumps(stats, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps(stats, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
