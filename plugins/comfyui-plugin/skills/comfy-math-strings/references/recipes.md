# ComfyUI math & strings — Recipes

Worked compute and string graphs. Entry point: [`../SKILL.md`](../SKILL.md) § Recipes.

## Resolution from megapixels and aspect ratio

`ResolutionSelector` (core) does this for its preset ratios. For a ratio that is
not in its list, use two `ComfyMathExpression` nodes and take the INT output:

```
width:   int(sqrt(a * 1e6 * b) / 8) * 8      a = megapixels, b = width / height
height:  int(sqrt(a * 1e6 / b) / 8) * 8
```

For 1.0 MP and 16:9 the width is 1328 and the height 744. Replace 8 with 16 or
32 for models that need a larger multiple.

## Filename from the source image's name

Use this when the browser's `%LoadImage.image%` token is not enough, for example
because the extension has to go or the prompt is queued through the API.

```
LoadAndResizeImage (kjnodes) ─ image_path ─► RegexReplace
                                              regex_pattern: ^.*[/\\]|\.[^.]+$
                                              replace:       (empty)
                                                  │ values.a
SeedNode ─ values.b ─────────────────────────► StringFormat
                                              f_string: %year%-%month%-%day%/{a}_s{b}
                                                  │
                                              SaveImage.filename_prefix
```

`/data/in/michael.v2.jpg` with seed 42 is saved as
`2026-12-23/michael.v2_s42_00001_.png`. The date tokens in this string are the
ones that the server replaces; `%date:...%` would stay literal here.

## Trigger words joined into one prompt

```
PrimitiveString (trigger 1) ─┐
PrimitiveString (trigger 2) ─┼─► JoinStringMulti (delimiter ", ") ─► StringFunction|pysssss (tidy_tags yes) ─► CLIPTextEncode
PrimitiveStringMultiline ────┘
```

`tidy_tags` removes doubled separators that come from the inputs themselves.

## CFG sweep

```
easy rangeFloat (step mode, start 3, stop 12, step 1, Inclusive) ─► KSampler.cfg ─► VAEDecode ─► SaveImage
```

The node returns a list, so the sampler and everything after it run once per
value and no loop is needed. `easy rangeInt` does not fit here: ComfyUI rejects
an INT link into a FLOAT input. To convert one, use the FLOAT output of a
`ComfyMathExpression` with the expression `a`.
