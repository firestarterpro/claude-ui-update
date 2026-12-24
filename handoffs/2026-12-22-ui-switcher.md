# Handoff: ui-switcher (Claude Code UIs)

Last updated: 2026-12-24 09:36 Central

## Goal
Good-looking, readable backgrounds for the Claude Code tab that show usage, easy to switch, perfected one at a time: Bars first, then Ocean.

## Next action
The owner opens a new chat, runs `/ui demo` and looks at the cups. Easy settings if something is off:

- Cups too faint or too strong: `STRENGTH` (0.55), lettering `WORDS` (0.7), in `hooks/layout.ts`. `STRENGTH` is repeated in `hooks/liquid.ts`.
- Numbers through the boxes: `BOX_SOLID` (0.96) and `BOX_POURING` (0.8) in `hooks/uis.ts`.

## State
| Item | Evidence |
| --- | --- |
| `/ui` switcher with Bars, Ocean, Plain; picker buttons; choice saved for all chats | Tests pass; a fresh `claude -p` session loads it; not seen in the real app |
| Cups v5: context, cache, cost, then week and 5-hour in one cup with a glass wall; places set in pixels from the sidebar | 10 tests pass; a real `claude -p` session loads it; the real files drawn at 1080 x 1842 (the owner's window), 1914 x 1078 and phone width, with a pour and a drain looked at. Not seen in the real app |
| Neon cups (v4): tapered cups 55% of the window tall, slime lettering in each cup's color, blue and silver on pitch black, stream from the top of the page | 10 tests pass; the app's checker accepts the shader at full sharpness; the real drawing and a converted copy of the shader were looked at on the owner's graphics chip, wide and narrow, 3.7 ms a frame; a real `claude -p` session loads it. Not seen in the real app |
| Liquid bars (v3) | The owner's next request shows they saw it: numbers showed through the boxes too much |
| Text boxes on Bars and Ocean, Bars glass 0.5 to 0.2; an app that refuses boxes gets the old, more solid chat | Tests pass; not seen in the real app |
| Pop-ups with Close and Quiet 4h | Tested; an earlier version was seen working in the app |
| Ocean, blur removed | Mock-up only. Meta AI art batches 1-2 of 4 are in |
| code-tab-hud, Pace Orb | Older, finished, both off. `/ui` does not switch them |


## Owner decisions
- 2026-12-24, after v4: the context cup was not visible, and the week and 5-hour limits move to the right and share one cup in a better way. Claude's choice: one cup, a wall down the middle, each side on its own 0 to 100 scale.
- 2026-12-22, after v3: numbers must not show through the text so much; numbers and names in a slime font, about the same size, in their cup's color; bars shaped like cups, not reaching the top; fainter bars ("more opaque or faint" was read as more see-through); pitch black background; neon Dallas Cowboys colors. Drawn with colors and jersey stripes only, no team logo, since this repo is public.
- 2026-12-22, liquid bars: wide bars stay behind the chat; numbers sit in the middle of each bar, disappear when its pour starts and reappear after it (this replaced numbers at the top); realistic pour from the top whenever a bar rises 1 point (cost: $0.25), and nothing moves otherwise; make the text work with the pour, by moving it for a moment or letting the pour show over it.
- Cost bar bigger and apart from the agents. Agents become small emoji characters by type, each on a random blue-collar job with slight movement and a small label: what, task, where from, how long.
- Bars are wide and colorful, behind the text, always on: context, week and 5-hour sharing one bar, cache timer, agents, cost.
- Make them look cool, with the chat more solid over them. Chat text goes in its own boxes.
- Nothing above the message box except pop-ups, and those must be closable.
- Organize all the UIs in this repo, with an easy way to switch.

Claude's defaults, not confirmed: amber at 80, red at 95; pop-ups at 50, 80, 90, 95; Close 2 h, Quiet 4 h; one cost block is $5; glass 0.2 for bars, 0.45 for ocean; boxes 0.96 solid on bars, 0.8 while a cup pours.

## Lesson
The owner's window is about 1080 x 1842 on the portrait monitor, with the sidebar open. v4 was only checked at 1914 x 1078, and placed cups by percent of the window, so the context cup sat behind the sidebar (a fixed 255 px or so). Always draw at 1080 x 1842 first. Cups start 300 px in (`left` in `LAYOUTS`, repeated in `liquid.ts`); a sidebar dragged wider than that would cover the context cup again.

## Open
- Ocean: finish Meta batches 3 (crab, anemone, coral, kelp, sunken ship) and 4 (whale, turtle, ray, octopus), or leave it as is.
- Publishing: nothing is committed or pushed. This repo is public. Work is on local branch `ui-switcher`; ask before publishing.

## Where things are
- Repo: `<local checkout>`. The README lists every UI.
- Mod: `plugins/ui-switcher`. `hooks/bars.ts` draws the still bars, `hooks/liquid.ts` the pour, `hooks/layout.ts` their places, `hooks/crew.ts` the workers, `hooks/slime.ts` the lettering, `hooks/uis.ts` holds the looks, `hooks/register.tsx` the behavior, `hooks/ocean/` the ocean.
- It runs live from that folder through `CLAUDE_CODE_PLUGIN_DIRS` in `~/.claude/settings.json`. Keep branch `ui-switcher` checked out and do not clear the folder.
- Style rules: load the `plugin-authoring` skill, then read the "Style" section of its `look.md`.
- Check with `claude plugin test ./plugins/ui-switcher` and `claude plugin validate ./plugins/ui-switcher`.
- Obsolete after an app restart: `~/.claude/mods/living-ocean`. Also `~/.claude/mods-archive`, except its `art-handoff` renders, which are not in the repo. Recycle Bin only, and tell the owner first.
- stacks-attacks: `index/sources/proj-claude-ui-update.md` was changed from RETIRE to IMPROVE, uncommitted. That repo also has other uncommitted changes that are not from this work.

## Constraints and lessons
- Suggest the better option up front, including adjustable settings. The ocean was blurry only because its blur and tint were set too high, and the owner was told, wrongly, that it could not be fixed. Text boxes should have been offered first too.
- Short answers, little on-screen text, no test windows popping up on the owner's screen.
- Windows Transparency effects must be on for anything behind the chat to show.
- The picture fills the whole window (seen in the owner's 1914 x 1078 screenshots), not the chat panel. The sidebar (about 255 wide), title bar (48) and message box cover part of it, and the drawing cannot tell whether the sidebar is open. Chat text scrolls up to the title bar.
- The owner's PC: Intel Arc 130V built-in graphics, 15.7 GB memory with 0.7 GB free when checked. The mock-up ran all five pours at 28-30 fps there at 1914 x 1078.
- Large animated layers cost a lot of GPU. Move only what carries meaning.
- A nested `<svg>` ignores `x`, `y`, `width` and `height` from CSS here, so give it attributes. The tests passed while the picture was broken: draw it and look.
- The message box, permission prompts, questions and code blocks keep the app's own look.
