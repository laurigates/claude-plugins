# Story, Captions and Review

## Contents

- [Structure](#structure)
- [Length](#length)
- [Captions](#captions)
- [Cold Read](#cold-read)
- [Review](#review)

## Structure

One idea, told as something that happens to someone. A list of features is not a
story.

| Beat | Share | What it does |
|---|---|---|
| Hook | First 3 s | The game itself, moving, with something odd or urgent in it. No logo, no slow pan |
| Rule | To about a third | What the player does, seen being done, with the HUD on |
| Trouble | To about two thirds | It gets worse, one step per shot. Vary the pace: a held shot before a fast run |
| Turn | One shot | The moment that only this game has |
| Title | 2–4 s | Name, and where to get it |
| Button | 1–2 s, optional | After the title: something set up earlier pays off |

Most viewers see the start without sound, so the first shots have to work muted.

Write about four short drafts, each from a different angle: the player, the enemy,
one object, the end first. Then have one judge pick the best beats and merge them
into one script. Judge by the hook and the turn, not by how much of the game is
covered. The cold read comes after the merge.

For comedy: show the gag before any text names it, keep faces and words serious,
let the joke land in silence, and never explain it. Laugh at situations, not at
people.

## Length

| Film | Length | Shots |
|---|---|---|
| Teaser, social | 15–30 s | 5–8 |
| Store or announcement | 45–90 s | 15–25 |
| Loop for a page or a stand, silent | 10–15 s | 3–5 |

Hold a shot 3–5 s when the viewer has to understand it, and 1–2 s in a run of
similar ones. Set `target_seconds` in the storyboard.

## Captions

- One short sentence. 15 characters a second is the limit `trailer.py` warns at.
- Say what the picture can't: a time, a number, a consequence. Never what it shows.
- No insider words. A caption that needs the game's documentation is cryptic.
- Write each language for itself. A translated joke is usually not one. Mark a
  language that nobody has proofread as a draft.
- Keep captions off the HUD: `style.margin`, or `position: top`.

## Cold Read

Before filming, give the draft or its shot list to a reader who has not seen the
game or the brief: a colleague, or a fresh agent with only the list. Ask:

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
- [ ] The title is readable at phone size
- [ ] Every language: right text, right length, nothing cut off
- [ ] A person has listened to it, on speakers and on a phone
