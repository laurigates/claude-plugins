# ComfyUI image utilities — Image → Prompt (Captioners)

Choosing between Florence-2, WD14, BLIP and DeepDanbooru, their nodes, and where each one stores its model. Entry point: [`../SKILL.md`](../SKILL.md).

## Which captioner?

| Captioner | Output | Best for |
|---|---|---|
| Florence-2 (comfyui-florence2) | Sentences; also tags, OCR, regions | General images. PromptGen variants write prompts |
| `WD14Tagger\|pysssss` (comfyui-wd14-tagger) | Booru tags (`1girl, solo, sitting`) | Anime and illustration models |
| `BLIPCaption` (comfyui-art-venture) | One short sentence | A quick description |
| `DeepDanbooruCaption` (comfyui-art-venture) | Booru tags | Older alternative to WD14 |

Core `TextGenerateV2` also describes an image when its `clip` input is a text
encoder with vision support.

All of them download weights on first use, into the ComfyUI models directory or
their own pack, **not** into the Hugging Face cache. `HF_HOME` therefore does
not move them; put the models directory on the large disk. For downloading
weights by hand, see `tools-plugin:hf-downloads`.

## Florence-2

```
DownloadAndLoadFlorence2Model ─► Florence2Run (task, image) ─► caption (STRING)
```

- `DownloadAndLoadFlorence2Model` downloads into `models/LLM/<name>` and reuses
  that folder afterwards. `Florence2ModelLoader` lists what is already there.
- `Florence2Run.task` picks the output: `caption`, `detailed_caption`,
  `more_detailed_caption`, `ocr`, `docvqa`, `prompt_gen_*` and others. The
  `prompt_gen_*` tasks need a PromptGen model.
- Outputs: `image`, `mask`, `caption`, `data`.

| Model in the dropdown | Use |
|---|---|
| `microsoft/Florence-2-base`, `microsoft/Florence-2-large` | Pretrained base models |
| `microsoft/Florence-2-base-ft`, `microsoft/Florence-2-large-ft` | Fine-tuned on several downstream tasks |
| `HuggingFaceM4/Florence-2-DocVQA` | Questions about documents |
| `MiaoshouAI/Florence-2-large-PromptGen-v2.0` (and `base`, `v1.5`) | Prompt-style captions and tags |
| `gokaygokay/Florence-2-Flux-Large`, `gokaygokay/Florence-2-SD3-Captioner` | Captions in the style of Flux and SD3 prompts |

PromptGen variants are complete models, not LoRAs.
`DownloadAndLoadFlorence2Lora` is a separate adapter loader for the `lora` input.

## WD14

One node, `WD14Tagger|pysssss`. It needs `onnxruntime`, or `onnxruntime-gpu` for
CUDA, in the Python environment that runs ComfyUI.

| Input | Default | Effect |
|---|---|---|
| `model` | `wd-v1-4-moat-tagger-v2` | The `*-v3` taggers are the newer generation |
| `threshold` | 0.35 | Minimum score for general tags |
| `character_threshold` | 0.85 | Minimum score for character names |
| `exclude_tags` | empty | Comma-separated tags to drop |
| `replace_underscore` | off | `red_dress` becomes `red dress` |
| `trailing_comma` | off | Ends the output with a comma |

Set the `HF_ENDPOINT` environment variable to download from a mirror.

## BLIP and DeepDanbooru

- `DownloadAndLoadBlip` (or `BLIPLoader` for a file that is already in
  `models/blip`) → `BLIPCaption`. Length is set by `min_length` (24) and
  `max_length` (48), counted in tokens.
- `DeepDanbooruCaption` needs no loader. Its `threshold` defaults to 0.5.

## Caption into a prompt

Wire the caption STRING into the `text` input of the encoder. To have a language
model expand it first, put `TextGenerateV2` between them, or any LLM node that
the instance has.
