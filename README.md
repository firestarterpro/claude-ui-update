# Claude UI Update

Mods for the Claude desktop app's Code tab, built for a portrait monitor (about 1080 px wide). This repository is a plugin marketplace, so it can hold more mods as they come.

## The UIs

| UI | What it is | State | Turn it on |
| --- | --- | --- | --- |
| **Bars** | Neon cups behind the chat on pitch black: context, cache timer, cost, and one split cup for week and 5-hour. A cup that rises is poured. Agents are small workers | In use, being tuned | `/ui bars` |
| **Ocean** | Living ocean behind the chat. Context adds creatures, limits darken the water | Works, art half done (Meta AI batches 1-2 of 4) | `/ui ocean` |
| **Plain** | Navy colors only | Works | `/ui plain` |
| **HUD** | Chat list, project chips, usage history in rows above the message box | Finished, off. Does not draw in project Threads | Install `code-tab-hud`, below |
| **Pace Orb** | Floating desktop gauge outside Claude, fed by Observatory | Finished, off | `orb/pace-orb.ps1 -Install` |

Switch with **`/ui`** in any Code tab chat: it shows a button for each background. `/ui demo` previews busy numbers for 30 seconds. The choice is saved, and other open chats follow within 15 seconds.

## Mods

### ui-switcher (v0.1.0)

Bars, Ocean and Plain, in `plugins/ui-switcher`. Needs Windows **Transparency effects** on.

- **How solid the chat is**: `glass.opacity` for each UI in `hooks/uis.ts` (0 is clear, 1 is solid), and `blur` for how soft the picture is.
- **How solid the text boxes are**: `BOX_SOLID` in `hooks/uis.ts` (now 0.96). Box colors and corners are in `boxes()` just below it.
- **How clear the boxes turn while a bar pours**: `BOX_POURING` in the same file. Set it to `BOX_SOLID` to keep them still.
- **How bright the cups and their lettering are**: `STRENGTH` and `WORDS` in `hooks/layout.ts`. The slime letters are in `hooks/slime.ts`.
- **Where the cups stand**: `hooks/layout.ts`; `hooks/liquid.ts` repeats the numbers, so change both. Animals and jobs for agents are in `hooks/crew.ts`.
- **Add a UI**: add a row to `UIS` in `hooks/uis.ts`, its id to `UiId` in `types/index.d.ts`, and its drawing to the `Backdrop` hook in `hooks/register.tsx`.
- **Pop-ups**: at 50, 80, 90 and 95% of context or a limit. Close hides one for 2 hours, Quiet for 4.
- **Ocean**: `/ui mix` brings new visitors. Seasonal art runs to 2027-04-30; a closable note appears from 2027-04-09.
- **While it is being tuned**, it runs straight from this folder through `CLAUDE_CODE_PLUGIN_DIRS` in `~/.claude/settings.json`, so the branch checked out here must contain it.

### code-tab-hud (v1.0.0)

How to read it: [GUIDE.md](GUIDE.md).

Everything sits in rows above the message box; nothing sits beside the chat unless you open a list.

- **Usage strip**: this chat's context with zones (● Roomy, ◐ Working, ▲ Wrap up, ◆ Hand off), the prompt-cache countdown, and the 5h and 7d limits with an even-pace mark and "resets" or "fills". The limits refresh every 5 minutes from the app, even while the chat is idle.
- **All chats**: a button in the strip ("◐ 3 thinking · 12 chats") opens a list of every Code tab chat, newest first with day groups, tabs for Thinking, Done and Open, a filter, and a search inside chats. Pressing a chat switches to it.
- **Project chips**: one chip a project, with its status and the context of its fullest chat. `⋯` pins or hides a project; "+N more" opens the Projects list (filter, sort, restore, how many chips).
- **Projects drawer**: pressing a chip opens that project's chats under the chips.
- **Activity line**: while Claude works, the running tool, the tool count, running agents and to-dos.
- **Usage history**: pressing the 5h or 7d figure opens charts of each limit window, the last 30 days, each model's weekly limit, and what fills this chat.
- **Effort picker**: sets the thinking effort for the next reply only.
- **Pop-up alerts**: context 80%, a limit ahead of pace, another chat finishing, stale figures (off by default).
- **Window glow**: amber edge from 60% context, orange from 80%, with an off switch.
- Commands: `/chats` opens the list; `/jump 2` or `/jump name` switches chats.

The limit figures exist only on Pro and Max plans.

## Features and status

The project is active again since 2026-12-22 (lifecycle IMPROVE in the stacks-attacks registry). Current work is `ui-switcher`, which swaps Claude Code looks with `/ui`; it is not on `main` yet. The mods below were retired on 2026-12-01 and are kept but switched off. Checked against the files on 2026-12-23; nothing was run.

| # | Feature | Status | Notes |
| --- | --- | --- | --- |
| 1 | Meter strip (context, cache, 5h, 7d) | retired | Code complete |
| 2 | Project chips | retired | Pin, hide, chip count, `/jump`. Not possible: Alt+1..9 and Ctrl K, plain number keys, right-click menus, hover cards, rename, color, new chat, open in window |
| 3 | Projects drawer | retired | Under the chips. Not possible: pushing the chat down from the top, share of weekly use per project |
| 4 | Activity line | retired | Code complete |
| 5 | Terminal row | parked | Not possible: the app's chat list does not say which chats are terminal sessions |
| 6 | Usage history | retired | Not possible: use by project |
| 7 | Pop-up alerts | retired | "Another chat finished" stands in for "chat needs you" |
| 8 | Window glow | retired | Code complete |
| 9 | Always-visible display (Pace Orb, `orb/`) | retired | Built as a separate script in place of a tray icon |
| 10 | Effort picker | retired | In the strip |
| 11 | All chats list | retired | Code tab chats only |

Known limit: the strip draws only while a chat's process is alive, and the desktop app evicts idle chats (`handoffs/2026-11-25-claude-ui-mod-not-drawing.md`). Project "Threads" chats have no place to draw.

## Pace Orb

`orb/pace-orb.ps1` (with `looks.ps1` and `effects.ps1`) is a Windows PowerShell 5.1 always-on-top gauge for the 5-hour and 7-day limits. It reads Observatory's `http://127.0.0.1:8766/api/limits` and, for chat context, local Claude Code transcripts.

```
powershell -NoProfile -ExecutionPolicy Bypass -File orb\pace-orb.ps1 -Install
powershell -NoProfile -ExecutionPolicy Bypass -File orb\pace-orb.ps1 -Uninstall
```

`-Install` adds a startup shortcut; `-Uninstall` removes it and stops the orb.

What the mod cannot know:

- **Done** means a chat finished since it was last on screen or opened from the mod. The app has no "unread" or "needs you" flag to read.
- A project is the chat's sidebar group, or its folder when it has no group.
- Another chat's context shows only while that chat is running or was recently active; an idle chat reports none.
- History charts fill in from the day the mod is installed.

## Install

From a shell:

```
claude plugin install code-tab-hud --marketplace firestarterpro/claude-ui-update --scope user
```

In a terminal session of Claude Code:

```
/plugin install code-tab-hud --marketplace firestarterpro/claude-ui-update
```

Answer `y` to add the marketplace, then pick the user scope so it loads in every session, Code tab included.

In the desktop app: click + next to the prompt box, then Plugins, Add marketplace with `firestarterpro/claude-ui-update`, then Add plugin.

## What the mod reaches

- The desktop app's own tools, read-only: the chat list, a chat's usage, search inside chats, the window layout. One write: the "Hide app sidebar" button.
- The system's link opener, only to open a chat's `claude://` link when you press a chat.
- Its own saved settings (`$.store`): switches, chip choices, seen stamps, limit readings.

It sends nothing to the network.

## Develop

```
claude plugin validate ./plugins/ui-switcher
claude plugin test ./plugins/ui-switcher
claude plugin validate ./plugins/code-tab-hud
claude plugin test ./plugins/code-tab-hud
```

Design notes and the feasibility map: [handoffs/2026-11-25-claude-ui-mod.md](handoffs/2026-11-25-claude-ui-mod.md).
