# ComfyUI image utilities — Image I/O

Loading, caching, sending and saving images outside model inference. Entry point: [`../SKILL.md`](../SKILL.md).

| Need | Node |
|---|---|
| Image or mask from a base64 string (API clients) | `ETN_LoadImageBase64`, `ETN_LoadMaskBase64` |
| Send the result over the WebSocket instead of saving it | `ETN_SendImageWebSocket`, or core `SaveImageWebsocket` |
| Keep an image in server memory and load it by id | `ETN_SaveImageCache`, `ETN_LoadImageCache` |
| Load with the alpha channel kept | `Bjornulf_LoadImageWithTransparency`; core `LoadImage` returns alpha as its mask output |
| Replace transparency with a color | `Bjornulf_RemoveTransparency` (black, white or greenscreen) |
| Load an image and the prompt stored in it | `Load image with metadata [Crystools]` |
| Save with extra metadata | `Save image with extra metadata [Crystools]` |
| Load a folder of images | `LoadImageDataSetFromFolder` (core): a subfolder of `input/`, returned as a list |
| Save images with a caption file for each | `SaveImageTextDataSetToFolder` (core) |

For metadata across a directory of finished files, use `comfy-metadata`.
