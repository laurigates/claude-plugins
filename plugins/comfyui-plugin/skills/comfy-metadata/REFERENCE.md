# ComfyUI metadata format reference

Checked against files written by ComfyUI 0.50.0's own save nodes. Anchors
name the function, not the line, because line numbers move with every
upstream pull.

## The two JSON forms

Every save path writes **two** related JSON blobs:

| Key | Form | Shape |
|---|---|---|
| `prompt` | API form | flat dict `{node_id: {inputs, class_type, _meta}}` — what the backend actually executed |
| `workflow` | UI form | graph form with `nodes`, `links`, `groups`, `extra`, `last_node_id`, `last_link_id` — what the frontend renders |

The summarizer in `comfy_meta.py` reads the **API form** because it
flattens reroutes/links/etc. into resolved `inputs` values, which is
easier to walk than the UI graph. If you need to *re-import* a workflow
into the ComfyUI editor, use the UI form via `extract -k workflow`.

`extra_pnginfo` is the open extension slot: any custom node can stash
JSON-serializable data there. By convention the UI's workflow JSON lives
under `extra_pnginfo["workflow"]`, which is why the second tEXt chunk is
named `workflow`. Other plug-ins (e.g. for citation metadata, model
provenance) sometimes add their own keys. The toolkit returns only `prompt`
and `workflow`; read any other key with the per-format snippet for that file.

## PNG — `tEXt` chunks

`SaveImage.save_images` in `nodes.py`:

```python
metadata = PngInfo()
metadata.add_text("prompt", json.dumps(prompt))
for x in extra_pnginfo:
    metadata.add_text(x, json.dumps(extra_pnginfo[x]))
img.save(path, pnginfo=metadata, compress_level=...)
```

PIL exposes the chunks as plain strings in `Image.info`:

```python
img = PIL.Image.open(path)
prompt   = json.loads(img.info["prompt"])      # API form
workflow = json.loads(img.info["workflow"])    # UI form
```

The `--disable-metadata` server flag short-circuits this whole block
(see also `ImageSaveHelper._create_png_metadata` in
`comfy_api/latest/_ui.py`).

## Animated PNG (APNG)

`ImageSaveHelper._create_animated_png_metadata` in `comfy_api/latest/_ui.py`
writes private `comf` chunks after the image data, one per key, each holding
`key + b"\0" + json` in Latin-1. PIL ignores chunk types it does not know, so
`Image.info` has neither key and a PIL-only reader reports "no metadata". Walk
the chunks instead, as `comfy_meta._read_png_comf` does.

## WebP — EXIF (the awkward one)

`ImageSaveHelper._create_webp_metadata` in `comfy_api/latest/_ui.py`:

```python
exif = pil_image.getexif()
exif[0x0110] = "prompt:{}".format(json.dumps(prompt))      # Model
tag = 0x010F                                                # Make
for key, value in extra_pnginfo.items():
    exif[tag] = "{}:{}".format(key, json.dumps(value))
    tag -= 1                                                # 0x010E, 0x010D, ...
img.save(path, exif=exif, ...)
```

**Two consequences:**

1. The value is **not** pure JSON — it's `"<key>:<json>"` (literal colon
   separator). Strip the prefix before `json.loads`. The toolkit does
   `value.split(":", 1)[1]`.
2. `extra_pnginfo` keys are placed in **descending tag order** starting
   from `0x010F`, not by name. To find the `workflow` blob, walk every
   EXIF tag in `getexif()` and split on the first `:` to identify each
   one by its embedded key.

The toolkit handles both in `comfy_meta._read_pil`.

AVIF files from `SaveImageAdvanced` carry the same tags (`_avif_exif` in
`comfy_extras/nodes_images.py`), and PIL reads them the same way.

## EXR — header attributes

`inject_exr_metadata` in `comfy_extras/nodes_images.py` inserts one
`string` attribute per key (`prompt`, `workflow`, …) into the OpenEXR header.
`comfy_meta._read_exr` parses the header without an OpenEXR library.

## MP4 / WebM — two distinct dialects

Native ComfyUI `SaveVideo` (`comfy_extras/nodes_video.py`) passes this dict to
the video's `save_to`, which writes each entry as a container tag:

```python
metadata = {}
metadata.update(cls.hidden.extra_pnginfo)       # workflow ends up here
metadata["prompt"] = cls.hidden.prompt
```

→ Container metadata has **per-key tags**: `prompt`, `workflow`, plus
any extra. Each value is a JSON string. Matroska/WebM upper-cases the names
(`PROMPT`, `WORKFLOW`). Read an MP4 with:

```python
import av
c = av.open(path)
prompt   = json.loads(c.metadata["prompt"])
workflow = json.loads(c.metadata["workflow"])
```

Current VideoHelperSuite writes the same per-key tags. **Older
VideoHelperSuite releases** put everything into one container tag named
`comment` (MP4) or `COMMENT` (Matroska/WebM), which holds a single JSON
object:

```json
{"prompt": "<json-string>", "workflow": "<json-string>"}
```

So the prompt JSON is **double-encoded** — once for the inner string,
once for the wrapping object. Reader:

```python
import av, json
c = av.open(path)
blob = c.metadata.get("comment") or c.metadata.get("COMMENT")
wrap = json.loads(blob)                  # outer
prompt   = json.loads(wrap["prompt"])    # inner
workflow = json.loads(wrap["workflow"])
```

The toolkit auto-detects which dialect is in play: per-key first, fall
back to the `comment`/`COMMENT` blob.

### ffmpeg and MP4 tags

By default ffmpeg's MP4/MOV muxer writes only the tag names it has an atom
for (`comment`, `title`, `encoder`, …) and silently drops the rest. So
`prompt` and `workflow` need `-movflags use_metadata_tags` on **every** pass
through ffmpeg, `-c copy` included; `-map_metadata 0` is the default for a
single input and does not help.

```sh
ffmpeg -i in.mp4 -c copy -movflags use_metadata_tags out.mov
ffmpeg -i in.mp4 -c:v libx264 -crf 18 -movflags use_metadata_tags out.mp4
```

| Input tag | MP4/MOV output, no flag | with `use_metadata_tags` |
|---|---|---|
| `prompt`, `workflow` | dropped, `-c copy` or re-encode | kept |
| `comment` (one JSON object) | kept | kept |

WebM and Matroska accept any tag name, so WebM → WebM keeps all of them
without a flag.

## Audio (FLAC / MP3 / Opus)

`AudioSaveHelper` in `comfy_api/latest/_ui.py`. Same shape as native
SaveVideo — per-key container tags via PyAV, each value is
`json.dumps(...)`. The reader for FLAC and MP3 is the per-key MP4 one.

Ogg stores tags per stream, so for `.opus` files `container.metadata` is
empty and the keys are in `container.streams[0].metadata`.

## SVG and GLB

The toolkit does not read these. `SaveSVGNode` puts one JSON object
(`{"prompt": …, "workflow": …}`) in a CDATA section of a `<metadata>` element.
`SaveGLB` puts the per-key JSON strings in `asset.extras` of the glTF JSON
chunk when it builds the file from a mesh; a 3D file passed through is
written unchanged.

## `.latent` files

`SaveLatent.save` in `nodes.py`. Saves a safetensors with header
metadata:

```python
metadata = {}
metadata["prompt"] = json.dumps(prompt)
for x in extra_pnginfo:
    metadata[x] = json.dumps(extra_pnginfo[x])
# ... tae_latent_channels etc. for compatibility ...
safetensors.save_file({"latent": ...}, path, metadata=metadata)
```

Reader:

```python
from safetensors import safe_open
with safe_open(path, framework="pt") as f:
    meta = f.metadata() or {}
    prompt   = json.loads(meta["prompt"])
    workflow = json.loads(meta["workflow"])
```

## What goes into `extra_pnginfo`

The frontend sends two things:

- `extra_pnginfo["workflow"]` — the UI graph, for any prompt queued from the
  web UI. A prompt posted to the API carries it only if the client sent it
- arbitrary custom-node additions under their own keys

Every key in `extra_pnginfo` becomes a separate top-level metadata entry
on every output format (PNG tEXt chunk, WebP EXIF tag, MP4 metadata key,
etc.), so a single output can have more than the canonical two JSON
blobs. `extract` returns `prompt` and `workflow` only.

## Compatibility quirks

### WebP EXIF tag exhaustion

`_create_webp_metadata` starts at `0x010F` and decrements per
`extra_pnginfo` key. There's no overflow guard — if a workflow stuffs
many keys into `extra_pnginfo`, the tags run down into standard ones
(`0x0103` Compression, `0x0100` ImageWidth). In practice `extra_pnginfo` has
`workflow` plus maybe one or two pack-specific keys. The toolkit walks every
tag and skips any whose value is not `prompt:…` or `workflow:…`.

### Which video dialect will I see?

Files from `SaveVideo` and from current VideoHelperSuite have per-key tags.
A single `comment` blob means the file was written by an older
VideoHelperSuite. The toolkit reads both.

## Code anchors (verify against current `git HEAD`)

| What | File | Symbol |
|---|---|---|
| Core `SaveImage` PNG write | `nodes.py` | `SaveImage.save_images` |
| Core `SaveLatent` | `nodes.py` | `SaveLatent.save` |
| PNG metadata builder | `comfy_api/latest/_ui.py` | `_create_png_metadata` |
| Animated PNG metadata builder | `comfy_api/latest/_ui.py` | `_create_animated_png_metadata` |
| WebP EXIF metadata builder | `comfy_api/latest/_ui.py` | `_create_webp_metadata` |
| Audio metadata | `comfy_api/latest/_ui.py` | `AudioSaveHelper` |
| `SaveVideo` | `comfy_extras/nodes_video.py` | `SaveVideo.execute` |
| `SaveImageAdvanced` (16-bit PNG, EXR, AVIF) | `comfy_extras/nodes_images.py` | `inject_png_metadata`, `inject_exr_metadata`, `inject_avif_metadata` |
| `--disable-metadata` flag | `comfy/cli_args.py` | search for `disable-metadata` |

## Sanity-check commands

```sh
# Confirm a PNG has the workflow tEXt chunk
.venv/bin/python -c "from PIL import Image; print(list(Image.open('foo.png').info))"

# Confirm an MP4 has container metadata (for .opus read c.streams[0].metadata)
.venv/bin/python -c "import av; print(list(av.open('foo.mp4').metadata))"

# Strip JSON values to one line for quick eyeballing
.venv/bin/python -c "
import json, sys
from PIL import Image
i = Image.open(sys.argv[1])
for k in ('prompt','workflow'):
    if k in i.info:
        d = json.loads(i.info[k])
        print(f'{k}: {len(i.info[k]):,} chars, {len(d) if hasattr(d,\"__len__\") else \"?\"} top-level keys')
" foo.png
```
