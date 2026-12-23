# ComfyUI image utilities — Gotchas

Image and mask traps. Entry point: [`../SKILL.md`](../SKILL.md) § Gotchas.

- **A pack cannot replace a core node.** When a pack registers an id that core
  already has, ComfyUI keeps the core node. The kjnodes `SplitImageChannels` is
  therefore not the one that runs: core returns R, G and B as **images** and
  alpha as a mask.
- **Alpha of an RGB image is an empty (all-zero) mask** from core
  `SplitImageChannels`, not a white one.
- **"Concat" joins pictures side by side.** `ImageConcanate` and
  `ImageConcatMulti` make one larger image. For a batch use `BatchImagesNode`.
- **`ImageTile+` splits an image into tiles.** It does not repeat it as a
  pattern.
- **`ImageCropByMask` (kjnodes) does not return the position.** To paste the
  result back, use `ImageCropByMaskAndResize` with `ImageUncropByMask`, or take
  x and y from `MaskBoundingBox+`.
- **`LoadAndResizeImage.image_path` is the full path.** Strip the directory with
  `RegexReplace` before using it in a filename.
- **`ImageBatchMulti` and `ImageConcatMulti` do not grow by themselves.** Set
  `inputcount` and press **Update inputs**.
- **The tooling-nodes image cache is short-lived memory.** Entries expire after
  about 10 minutes, or earlier when the cache passes 100 MB, and never survive
  a restart.
- **WD14 and DeepDanbooru tags overlap but are not identical.** Use one of them
  per dataset.
- **WD14 on the CPU usually means that `onnxruntime` is installed without its
  GPU build.** Install `onnxruntime-gpu` with the Python that runs ComfyUI.
