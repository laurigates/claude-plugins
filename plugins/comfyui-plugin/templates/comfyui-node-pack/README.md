# {{ project-name }}

{{ description }}

> Part of a family of mobile-first ComfyUI usability packs
> ([gallery-loader](https://github.com/{{ publisher }}/comfyui-gallery-loader),
> [sampler-info](https://github.com/{{ publisher }}/comfyui-sampler-info)):
{% if shape == "gesture" -%}
> touch-friendly gestures and HTML modals that replace clunky native
> LiteGraph interactions, additive and non-clobbering.
{%- elsif shape == "shim" -%}
> small, individually-toggleable CSS shims that paper over upstream
> frontend bugs, additive and self-contained — each deleted when its fix ships.
{%- elsif shape == "standalone" -%}
> touch-friendly HTML modals launched from the toolbar/command palette
> that replace clunky native LiteGraph dialogs, additive and self-contained.
{%- else -%}
> touch-friendly HTML modals that replace clunky native LiteGraph
> controls, detected by widget name, additive and non-clobbering.
{%- endif %}

## Install

```sh
cd <ComfyUI>/custom_nodes
git clone https://github.com/{{ publisher }}/{{ project-name }}
cd {{ project-name }}
bun install
bun run build      # emit web/dist/ (served by ComfyUI)
```

Restart ComfyUI; hard-refresh the browser tab (Ctrl+Shift+R / Cmd+Shift+R).

## What it does

{{ description }}

It enhances {% if shape == "gesture" %}the canvas gesture it adds and which targets it acts on{% elsif shape == "shim" %}the CSS shims it injects and the upstream bugs they paper over{% elsif shape == "standalone" %}the modal it opens and how the user launches it{% else %}the widgets it enhances and the modal it opens{% endif %} — additive and mobile-first, always falling back to the
native control so serialized workflows never break. Expand this section with the
concrete before/after once the pack logic lands.

<!-- Hero screenshot: add the containerized screenshot pipeline with the
     `comfyui-screenshot-pipeline` skill (`just screenshots`), then embed the
     committed docs/*.png here with an italic caption, like the sibling packs. -->

## Compatibility

{% if shape == "gesture" -%}
- ComfyUI: modern Vue frontend (`comfyui-frontend-package >= 1.40`) for
  the canvas pointer-event model (`app.canvas`, `ds.scale`/`ds.offset`).
{%- elsif shape == "shim" -%}
- ComfyUI: modern Vue frontend (`comfyui-frontend-package >= 1.40`) for the
  `registerExtension` boolean-settings + command API.
{%- elsif shape == "standalone" -%}
- ComfyUI: modern Vue frontend (`comfyui-frontend-package >= 1.40`) for the
  `registerExtension` action-bar/command launcher API.
{%- else -%}
- ComfyUI: modern Vue frontend (`comfyui-frontend-package >= 1.40`) for the
  `widget.onPointerDown` interception hook.
{%- endif %}
- Frontend changes take effect after `bun run build` + a browser hard-refresh —
  no ComfyUI restart.

## License

MIT — see `LICENSE`.
