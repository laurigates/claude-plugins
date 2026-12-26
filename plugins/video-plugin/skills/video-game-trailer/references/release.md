# Release Checklist

## Contents

- [Rights](#rights)
- [Staged or Real](#staged-or-real)
- [Platforms](#platforms)
- [Files to Deliver](#files-to-deliver)

## Rights

- [ ] Every sound, voice and picture has a row in `SOURCES.md`, with a link to the
      page that states the licence
- [ ] Generated music or voice: the plan it was made on allows this use, in the
      countries where the film is shown
- [ ] A voice belongs to someone who agreed to it, or to a licensed voice
- [ ] The licence of a store asset covers video as well as the game
- [ ] Credits that a licence requires are in the film or in its description
- [ ] Logos and names of an employer, a customer or a partner: they said yes
- [ ] No recognisable person, private data or unpublished partner data in any frame

What can't be confirmed is a question for the user, not a guess. An open question
about rights stops publishing, not the cut.

## Staged or Real

List what each part shows that the game doesn't do by itself, from the `STAGED=`
lines. For each, the user chooses: build it, reshoot it, or keep it. Stores expect
a trailer to show the game as it is, so a store version keeps only what a player
can meet. "Not final" in the description covers looks, not features.

## Platforms

Checked in December 2026. Read the linked page before an upload.

| | Steam ([docs](https://partner.steamgames.com/doc/store/trailer)) | YouTube ([docs](https://support.google.com/youtube/answer/1722171?hl=en)) |
|---|---|---|
| Size | Up to 1920x1080 | The native size, 16:9 |
| Frame rate | 30 or 60 | The one it was made in |
| Codec | H.264 and AAC | H.264 High and AAC, MP4 with fast start |
| Bit rate | 5 Mbps or more | 8 Mbps for 1080p30, 12 Mbps for 1080p60 |
| Sound | 44.1 or 48 kHz | 48 kHz |
| Languages | A trailer per language, with English as the base | A video per language, or extra audio tracks |
| Cover | 1920x1080 without text | `video-thumbnail` |
| Good to know | The first trailer should be mostly gameplay, and a short muted preview is made from it | Chapters go in the description: `video-chapters-youtube` |

For chat and messengers, set `share_max_mb`: `trailer.py check` then makes
`<name>-share.mp4`. Look at small text in it before sending.

## Files to Deliver

- [ ] The film, one per language, passed by `trailer.py check`
- [ ] The share copy
- [ ] A cover picture (`video-thumbnail`)
- [ ] A silent loop, if a page or a stand needs one: a storyboard of its own, with
      the same recordings
- [ ] The description text: what the game is, where to get it, credits
- [ ] The staged list, and what is still open

In the pull request, say which build was filmed and how to make the film again.
