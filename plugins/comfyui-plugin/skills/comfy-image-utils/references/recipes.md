# ComfyUI image utilities — Recipes

Worked image graphs. Entry point: [`../SKILL.md`](../SKILL.md) § Recipes. A filename built from the source image's name is in the recipes of `comfy-math-strings`.

## Caption a folder of images

```
LoadImageDataSetFromFolder ─ images (list) ─┬─► Florence2Run ─ caption ─► texts ┐
   folder: a subfolder of input/            │                                   ▼
                                            └─────────────────► images ─► SaveImageTextDataSetToFolder
```

The loader returns a list, so `Florence2Run` runs once per image, and no loop is
needed. The save node writes `image_00000.png` and `image_00000.txt` pairs into
its folder. The original filenames are not kept.

## Crop, process, paste back

With kjnodes:

```
image ─┬─► ImageCropByMaskAndResize ─ images ─► (process) ─► source ┐
mask ──┤        ├─ masks ─────────────────────────────────► mask    ├─► ImageUncropByMask
       │        └─ bbox ──────────────────────────────────► bbox    │
       └──────────────────────────────────────────────────► destination
```

With core and essentials:

```
mask ─► MaskBoundingBox+ ─ x, y, width, height ─► PrimitiveBoundingBox ─► ImageCropV2 ─► (process)
                                                                                            │ source
image ─ destination ─────────────────────────────────────────► ImageCompositeMasked ◄───────┘
                                                               x, y from MaskBoundingBox+
```

`ImageCompositeMasked` pastes at the size of `source`. If the processing step
enlarges the crop, resize it back to the box's width and height first. Give it a
blurred mask of the crop to hide the seam.

## Process a large image in tiles

```
LoadImage ─► SplitImageToTileList (1024 × 1024, overlap 128) ─► (process) ─► ImageMergeTileList
                                                                             final_width, final_height, same overlap
```

A 2048 × 2048 image gives 9 tiles. The middle part runs once per tile. If it
scales the tiles, multiply `final_width`, `final_height` and `overlap` by the
same factor.
