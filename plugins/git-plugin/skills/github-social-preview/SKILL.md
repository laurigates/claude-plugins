---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
name: github-social-preview
description: "Generate 1280x640 PNG social preview images for GitHub repos: prompts, exact crop, size limit, upload. Use when asked for social preview, Open Graph image, or repo images for social media."
user-invocable: false
allowed-tools: Bash(magick *), Bash(ls *), Read, Grep, Glob, Skill
---

# GitHub Social Preview Image Generator

Generate professional social preview images for GitHub repositories. These images appear when repository links are shared on social media platforms like Twitter, LinkedIn, Slack, and Discord.

## Requirements

- **An image generator.** Use the first one that is available:
  1. The `tools-plugin:generate-image` skill, when it is installed and a Gemini API key is set (the skill checks the key).
  2. The image tool, MCP server or script the session has.
  3. None: give the user the finished prompt, or draw a simple text-and-logo card with ImageMagick.
- **ImageMagick 7** (`magick`) for cropping and size checks.

## GitHub Specifications

| Requirement | Value |
|-------------|-------|
| **Minimum dimensions** | 640 × 320 pixels |
| **Recommended dimensions** | 1280 × 640 pixels |
| **Aspect ratio** | 2:1 (width:height) |
| **File formats** | PNG, JPG, GIF |
| **Max file size** | 1 MB |
| **Transparency** | Supported (PNG only) |

## Best Practices for Social Previews

### Design Guidelines

1. **Keep it simple**: Social previews appear at various sizes; complex details get lost
2. **Bold text/titles**: If including text, make it large and readable at thumbnail size
3. **Brand consistency**: Use project colors, logos, or mascots
4. **High contrast**: Ensure visibility in both light and dark modes
5. **Safe zone**: Keep important content away from edges (10-15% margin)

### Content Suggestions

- **Project name/logo**: Primary visual identifier
- **Brief tagline**: What the project does in 3-5 words
- **Visual metaphor**: Icon or illustration representing functionality
- **Brand colors**: Consistent with README badges or documentation

### Transparency Considerations

PNG transparency can be beneficial for dark mode, but test against:
- White backgrounds (default Twitter, LinkedIn)
- Dark backgrounds (Discord, Slack dark mode)
- Colored backgrounds (various platforms)

## Usage

### Generate

Fill in this prompt. Use the Skill tool to invoke `tools-plugin:generate-image` with the
prompt and `--aspect 16:9 --resolution 2K --output social-preview.png` (16:9 is the closest
ratio to 2:1 it offers). Give another generator the same prompt, ratio, size and file name:

```
Professional GitHub social preview image for [PROJECT NAME]: [DESCRIPTION].
Modern, clean design with bold typography. Tech-focused aesthetic.
Include visual elements representing [KEY FEATURE].
Keep text and logo inside the middle 80% of the height; the top and bottom are cropped.
```

### Prompt Templates

#### Developer Tool / CLI
```
Professional GitHub social preview for a developer tool called "[NAME]".
Modern terminal aesthetic with code-inspired elements.
Bold, readable project name. Dark background with syntax highlighting colors.
Clean, minimalist design suitable for social media sharing.
```

#### Library / Framework
```
GitHub social preview for "[NAME]" - a [LANGUAGE] library for [PURPOSE].
Abstract geometric patterns representing [CONCEPT].
Project name in bold modern typography.
Professional tech aesthetic with gradients.
```

#### Application / Service
```
Social preview image for "[NAME]" application.
Illustrate the core functionality: [DESCRIPTION].
Clean UI mockup or abstract representation.
Vibrant colors with professional polish.
```

#### Data / ML Project
```
GitHub preview for "[NAME]" - [DESCRIPTION].
Data visualization or neural network inspired graphics.
Modern scientific aesthetic with clean typography.
Blue and purple color scheme.
```

### With Reference Image (Style Transfer)

Pass the brand image (`--reference <path>` for `tools-plugin:generate-image`) with this prompt:

```
GitHub social preview in the style of the reference.
Include project name "[NAME]" prominently. Maintain brand consistency.
```

## Post-Generation Steps

### 1. Verify Dimensions

```bash
# Check image dimensions
magick identify social-preview.png
# A 16:9 source needs the crop in step 2
```

### 2. Crop to 1280x640

```bash
# Fill 1280x640 and crop the excess (from 16:9: 40 px off the top and the bottom)
magick social-preview.png -resize '1280x640^' -gravity center -extent 1280x640 github-preview.png

# Or keep the whole image and pad the sides
magick social-preview.png -resize 1280x640 \
  -background '#1a1a1a' -gravity center -extent 1280x640 github-preview.png
```

`-resize '1280x640!'` stretches a 16:9 image out of proportion.

### 3. Optimize File Size

```bash
# Optimize PNG (must be under 1MB)
magick github-preview.png -strip -quality 95 optimized-preview.png

# Check file size
ls -lh optimized-preview.png
```

### 4. Preview in Context

Before uploading, preview how the image will appear:
- Open in browser at small sizes (200px, 400px width)
- Test on light and dark backgrounds
- Verify text is readable

## Uploading to GitHub

1. Navigate to repository **Settings**
2. Scroll to **Social preview** section
3. Click **Edit** → **Upload an image**
4. Select your optimized PNG file

The preview may take a few minutes to propagate across platforms.

## Troubleshooting

### Image not displaying on social media
- Platforms cache the old image; [LinkedIn's Post Inspector](https://www.linkedin.com/post-inspector/) and [Facebook's Sharing Debugger](https://developers.facebook.com/tools/debug/) refetch it
- Ensure repository is public (private repos can't share previews)
- Wait 5-10 minutes for propagation

### File too large
```bash
# Reduce quality
magick social-preview.png -quality 85 -strip smaller.png

# Convert to JPEG (smaller but no transparency)
magick social-preview.png -quality 85 preview.jpg
```

### Text not readable at small sizes
- Increase font size in prompt
- Simplify design
- Use high contrast colors
- Consider removing text entirely

## When to Use This Skill

| Use this skill when... | Use other skills instead when... |
|---|---|
| Creating or refreshing a repository's social preview image | Generating arbitrary images from a text prompt — use `tools-plugin:generate-image` |
| Producing project thumbnails for documentation | Resizing or optimizing an existing image — use `imagemagick-conversion` |
| Generating Open Graph images for GitHub Pages | Producing complex illustrations or pixel-perfect layouts (use a dedicated design tool) |
| You want repo metadata (name, language, description) auto-fed into the prompt | Producing animated GIF previews (use video editing tools) |

## Related Skills

- **tools-plugin:generate-image** - Image generation from a text prompt (costs API credit)
- **imagemagick-conversion** - Image resizing and optimization
- **git-repo-detection** - Detect repository context for automated prompts
