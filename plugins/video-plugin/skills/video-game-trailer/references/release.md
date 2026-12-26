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
- [ ] A quote or an award: the source allows it, and the words are exact
- [ ] Logos and names of an employer, a customer or a partner: they said yes
- [ ] The age rating or its logo, where the store or the country asks for it
- [ ] No recognisable person, private data or unpublished partner data in any frame

What can't be confirmed is a question for the user, not a guess. An open question
about rights stops publishing, not the cut.

## Staged or Real

List what each part shows that the game doesn't do by itself, from the `STAGED=`
lines. For each, the user chooses: build it, reshoot it, or keep it. A store version keeps only what a player can meet:

- Steam requires at least one trailer of real gameplay and shows it first
  ([review](https://partner.steamgames.com/doc/store/review_process)).
- Apple takes only footage captured on the device, 30 s at most
  ([app previews](https://developer.apple.com/app-store/app-previews/)).
- Google Play asks for at least 80% of what the user will experience, and plays only
  the first 30 s by itself
  ([preview assets](https://support.google.com/googleplay/android-developer/answer/9866151)).

YouTube requires a tick when AI made something that seems real, and names generated
music as an example ([disclosure](https://support.google.com/youtube/answer/14328491)).

## Platforms

Checked in December 2026. Read the linked page before an upload.

| | Steam ([docs](https://partner.steamgames.com/doc/store/trailer)) | YouTube ([docs](https://support.google.com/youtube/answer/1722171?hl=en)) |
|---|---|---|
| Size | Up to 1920x1080 | The native size. 16:9 fills a desktop player, 9:16 a phone |
| Frame rate | 30 or 60 | The one it was made in |
| Bit rate | 5 Mbps or more: pass a lower `--crf` to `assemble` if a calm film has less | 8 Mbps for 1080p30, 12 Mbps for 1080p60 |
| Languages | A trailer per language, with English as the base | A video per language, or extra audio tracks |
| Cover | A frame of the film at 1920x1080, without text: `video-thumbnail` with `--size 1920x1080` | `video-thumbnail`, 1280x720 |
| Good to know | A six-second loop is made from the first trailer | Chapters go in the description: `video-chapters-youtube` |

For chat and messengers, set `share_max_mb`: `trailer.py check` then makes
`<name>-share.mp4`. Look at small text in it before sending.

## Files to Deliver

- [ ] The film, one per language (`trailer-en.mp4`), passed by `trailer.py check`
- [ ] The share copy
- [ ] For a press kit or a translator: the film without captions, from a copy of the
      storyboard without its texts
- [ ] A cover picture (`video-thumbnail`)
- [ ] A silent loop, if a page or a stand needs one: a storyboard of its own, with
      the same recordings
- [ ] The description text: what the game is, where to get it, credits
- [ ] The staged list, and what is still open

In the pull request, say which build was filmed and how to make the film again.
