# Story, Captions and Review

## Contents

- [Structure](#structure)
- [Length](#length)
- [Music](#music)
- [Captions](#captions)
- [Accessibility](#accessibility)
- [Cold Read](#cold-read)
- [Review](#review)

## Structure

One idea, told as something that happens to someone. A list of features is not a
story.

| Beat | Share | What it does |
|---|---|---|
| Hook | First 3 s | The game itself, moving, with something odd or urgent in it. No logo, no slow pan |
| Rule | To about a third | What the player does, seen being done, with the HUD on |
| Trouble | To about two thirds | It gets worse, or there is more of it, one step per shot. Vary the pace: a held shot before a fast run |
| Turn | One shot | The moment that only this game has |
| Title | 3–4 s | Name, and the one thing to do next: wishlist, play, sign up |
| Button | 1–2 s, optional | After the title: something set up earlier pays off |

Store pages and feeds often start a video muted, so the first shots have to work
without sound.

Write about four short drafts, each from a different angle: the player, the enemy,
one object, the end first. Then have one judge pick the best beats and merge them
into one script. Judge by the hook and the turn, not by how much of the game is
covered. The cold read comes after the merge.

For comedy: show the gag before any text names it, keep faces and words serious,
leave a beat after the joke, and never explain it. Laugh at situations, not at
people.

## Length

| Film | Length | Shots |
|---|---|---|
| Teaser, social | 15–30 s | 5–8 |
| Store or announcement | 45–90 s | 15–25 |
| Loop for a page or a stand, silent | 10–15 s | 3–5: hook, trouble, turn, a short title |

Hold a shot 3–5 s when the viewer has to understand it, and 1–2 s in a run of
similar ones. A longer film is fine while every shot
adds something new. Set `target_seconds` in the storyboard, and `fps` to 60 for a
fast action game.

## Music

A track chosen before the draft gives the film its shape; one laid under a finished
cut rarely fits. Pick a passage that builds under the trouble, drops or stops on the
turn, and ends on the title. Use `skip` and `hit` in the music's cue to put that
moment on the turn, and move cuts to the beat nearby. A film without music is a
choice too: the game's own sounds carry a comic or a tense one.

## Captions

- One short sentence. 15 characters a second is the limit `trailer.py` warns at.
- Say what the picture can't: a time, a number, a consequence. Subtitles of speech
  are the exception.
- No insider words. A caption that needs the game's documentation is cryptic.
- Write each language for itself. A translated joke is usually not one. Mark a
  language that nobody has proofread as a draft.
- Keep captions off the HUD: `style.margin`, or `position: top`.

## Accessibility

- No more than three flashes in any second, white or red most of all
  ([WCAG 2.3.1](https://www.w3.org/TR/WCAG22/#seizures-and-physical-reactions)).
  Look for hard cuts between dark and bright, lightning and hit effects.
- Every spoken line has its text on screen. `voice` does this by default.
- What matters is not told by colour or sound alone.

## Cold Read

Before filming, give the draft or its shot list to a reader who has not seen the
game or the brief: a colleague, or a fresh agent with only the captions and what each shot shows.
Leave out what a note says about the meaning. Ask:

1. What happens?
2. What does the player do?
3. Which caption did you read twice?
4. Where would you stop watching?
5. What is odd or funny here? What was meant to be, and isn't?

Change the story, not the explanation. Stop after two rounds.

## Review

Of the finished film:

- [ ] The first 3 s show the game, and make sense muted
- [ ] Someone can say what the player does
- [ ] Each cut lands on an action or a beat, and none cuts off a gag
- [ ] No debug text, cursor, loading screen, test name or placeholder in any frame
- [ ] No real names, live data or internal addresses on screen
- [ ] Title, captions and any HUD number that matters are readable at phone size
- [ ] Nothing flashes more than three times in a second
- [ ] Every language: right text, right length, nothing cut off
- [ ] A person has listened to it, on speakers and on a phone
