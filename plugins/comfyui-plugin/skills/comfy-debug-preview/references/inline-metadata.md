# ComfyUI debug & preview — Inline Metadata

Reading the metadata of an input image during a run. Entry point: [`../SKILL.md`](../SKILL.md).

| Node | Use |
|---|---|
| `Load image with metadata [Crystools]` | Loads an image from `input/`; outputs image, mask, the stored prompt as JSON, and the raw metadata |
| `Metadata extractor [Crystools]` | Splits raw metadata into prompt, workflow, file info, and the whole as JSON, properties or CSV |
| `Metadata comparator [Crystools]` | Differences between two raw metadata inputs, for prompt, workflow or file info |

They read PNG text chunks and the EXIF data of JPEG and WebP files. Video, audio
and latent files are not supported.

To take one value out of the prompt, use `JSON extractor [Crystools]` with a
dotted path such as `3.inputs.seed`, where `3` is the node id.

For directories of outputs, video containers, or "which settings made this
file?", use `comfy-metadata`.
