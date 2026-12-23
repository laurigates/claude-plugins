---
created: 2026-07-07
modified: 2026-12-23
reviewed: 2026-12-23
name: comfy-image-utils
description: >-
  ComfyUI non-inference image ops: resize/crop/pad/tile/batch/mask utilities, plus image-to-text captioners (Florence-2, WD14, BLIP, DeepDanbooru). Use when manipulating images or generating captions/tags in a workflow.
allowed-tools: Read, Grep, Glob
---

# ComfyUI image utilities

Image and mask operations outside a diffusion model, plus image-to-text
captioners, whose setup (model downloads, ONNX) is most of the work.

ComfyUI core covers resizing, cropping, padding, batching, tiling, masks and
channels. Use a pack where the tables name one.

## When to Use This Skill

| Use this skill when... | Use instead when... |
|---|---|
| Manipulating images/masks outside of model inference (resize, crop, tile, batch) | Converting or compressing files outside ComfyUI -> `tools-plugin:imagemagick-conversion` |
| Generating a caption/tag from an image (Florence-2, WD14, BLIP) | Extracting metadata already embedded in an output -> `comfy-metadata` |

## Node names

Tables give the **registered type**. Essentials types end in `+`, pysssss types
in `|pysssss`, Crystools types in ` [Crystools]`; tooling-nodes types start with
`ETN_`, easy-use types with `easy ` and bjornulf types with `Bjornulf_`. Check
the instance's `/object_info/<type>` for the inputs.

## Resize, crop, pad

| You want… | Core node | Pack alternative |
|---|---|---|
| Exact size, a factor, longer or shorter side, total pixels, or match another image | `ResizeImageMaskNode` (`resize_type`) | `ImageResizeKJv2`, `ImageResize+` |
| Both sides a multiple of 8, 16 or 32 | `ResizeImageMaskNode`, "scale to multiple" | `divisible_by` on `ImageResizeKJv2`, `multiple_of` on `ImageResize+` |
| Set the longer side (also enlarges a smaller image) | `ImageScaleToMaxDimension` | `ConstrainImage\|pysssss` (its minimum size can also upscale) |
| Only shrink, never enlarge | none | `ImageResize+`, `condition` = "downscale if bigger" |
| Load, resize, and get the file path | none | `LoadAndResizeImage` (kjnodes): `image_path` output |
| Crop by coordinates | `PrimitiveBoundingBox` → `ImageCropV2` | |
| Crop to a mask | `ImageCropToMask` | `ImageCropByMaskAndResize` (kjnodes), when it has to be pasted back |
| Cut the edges off | none | `easy imageInsetCrop` |
| Pad | `ImagePadForOutpaint` (also gives the mask) | `ImagePadKJ` |

Models need sizes that are divisible by 8, and some by 16 or 32. Make that part
of the resize step instead of fixing it afterwards.

## Batch and list

| Need | Node |
|---|---|
| Several images into one batch | `BatchImagesNode` (core) |
| Consecutive images out of a batch | `ImageFromBatch` (core: `batch_index`, `length`) |
| Specific indexes | `GetImagesFromBatchIndexed` (kjnodes) |
| Repeat a batch N times | `RepeatImageBatch` (core) |
| Repeat up to a target count | `Repeat Image To Count` (yvann) |
| Reverse or shuffle | `ReverseImageBatch`, `ShuffleImageBatch` (kjnodes) |
| Batch to list | `RebatchImages` (core) with `batch_size` 1, or `ImageBatchToList+` |
| List to batch | `ImageListToBatch+` |
| Size and count | `GetImageSize` (core) |
| Images side by side in **one** picture | `ImageStitch` (core), `ImageConcanate` (kjnodes; the type is spelled this way), `ImageConcatMulti` |

A **batch** is one tensor `(B, H, W, C)`; all its images have the same size. A
**list** is separate values, and an ordinary node runs once for each. Samplers
and the VAE take batches. Use a list for images of different sizes.

## Masks

| Need | Core node | Pack alternative |
|---|---|---|
| Blur, or soften edges | `FeatherMask` (fades from the image border) | `MaskBlur+` (Gaussian) |
| Grow or shrink | `GrowMask` | |
| Invert, threshold, combine | `InvertMask`, `ThresholdMask`, `MaskComposite` | |
| Several masks into a batch | `BatchMasksNode` | |
| Mask from a color | `ImageColorToMask` (exact color) | `MaskFromColor+` (with tolerance) |
| Mask to image and back | `MaskToImage`, `ImageToMask` | |
| Bounding box as x, y, width, height | none | `MaskBoundingBox+` |
| Put a mask into the alpha channel | `JoinImageWithAlpha` | `ETN_ApplyMaskToImage` |

"Is the mask empty?" is a predicate: see `comfy-conditionals`.

## Channels

| Need | Node |
|---|---|
| R, G and B as images, plus alpha as a mask | `SplitImageChannels` (core) |
| RGB and alpha apart | `SplitImageWithAlpha` (core) |
| Merge three images, and optionally an alpha mask | `MergeImageChannels` (kjnodes) |
| Grayscale | `Bjornulf_GrayscaleTransform` |

## Tiling

| Need | Node |
|---|---|
| Overlapping tiles as a list, and back | `SplitImageToTileList` → `ImageMergeTileList` (core) |
| Rows × columns as a batch, and back | `ImageTile+` → `ImageUntile+` |
| One tile at a time by index | `ETN_TileLayout` with `ETN_ExtractImageTile` / `ETN_MergeImageTile` |

These cut pixels. Tiled *sampling*, where tiles are blended during denoising, is
a sampler feature and needs its own pack.

## Image I/O

Base64, WebSocket, in-memory cache, transparency, saving with extra metadata: [references/image-io.md](references/image-io.md).

## Image → prompt

Florence-2, WD14, BLIP and DeepDanbooru: choice, setup, and where each stores
its model: [references/captioners.md](references/captioners.md).

## Recipes

[references/recipes.md](references/recipes.md): captioning a folder, crop →
process → paste back, processing a large image in tiles.

## Gotchas

[references/gotchas.md](references/gotchas.md): node ids that a pack cannot
override, empty alpha channels, spatial versus batch joins, cache lifetime.

## Cross-refs

- `comfy-conditionals`: gating on a mask or a size.
- `comfy-flow-control`: loops and index switches.
- `comfy-math-strings`: resolution math and filenames.
- `comfy-debug-preview`: inspecting sizes and counts.
- `comfy-metadata`: metadata of finished files.
