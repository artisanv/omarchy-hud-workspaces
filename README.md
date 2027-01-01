<h1 align="center">HUD Workspaces</h1>

<p align="center">
  Workspace cards for the <a href="https://omarchy.org/">Omarchy</a> bar that you can name, colour,
  reorder and stack.
</p>

<p align="center">
  <a href="https://github.com/artisanv/omarchy-hud-workspaces/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/artisanv/omarchy-hud-workspaces?label=release"></a>
  <a href="LICENSE"><img alt="MIT licence" src="https://img.shields.io/badge/licence-MIT-green"></a>
  <img alt="Omarchy 4" src="https://img.shields.io/badge/Omarchy-4-blue">
</p>

<p align="center">
  <img src="preview.png" alt="HUD Workspaces 2.0: the stack list and grid with 13 cards, three themes, Auto-save and a terminal offering its program again" width="760">
</p>

A workspace bar widget for the [Omarchy](https://omarchy.org/) shell: HUD-style workspace
cards you can reorder, name, colour and decorate with emoji or your own icons, with transitions that follow
the order you see on the bar.

Version 2.0.0 · requires Omarchy 4 (Hyprland Lua config) · `jq`, `hyprctl` and `python3` on `PATH` (`ws-setup` and `ws-settings` also use `flock` from util-linux and `sha256sum` from coreutils).

**Tested with:** Omarchy 4.6 · Hyprland 0.56 and 0.57 · Quickshell 0.3 · Qt 6.11. Other
Hyprland versions may work; the widget warns in Settings when yours differs from the
tested one, and problems are written to `~/.local/state/hud-workspaces/log`.

## Highlights

- **Cards you can read.** Give each workspace a name, an emoji or your own icon, and a
  colour. The active card is filled with its colour; cards with windows are marked.
- **As many cards as you need.** Up to 99 workspaces. Cards that don't fit wait in a
  stack chip with a strip of their colours and a count; past ten, a scroll wheel shows on
  it. Its list scrolls, with a ruler beside it, finds a card as you type its name or
  number, and has a grid view with large icons. [More](#many-cards-the-overflow-stack)
- **Rooms come back as you left them.** Terminals reopen in their folder and offer to run
  their program again (Claude Code returns to the same conversation), floating windows
  go back to their place and size, and **Auto-save** keeps your setup every few minutes.
  [More](#rooms)
- **Colours that read in every theme.** Card colours are lifted or deepened just enough
  to stay readable on the theme's background, and the active card carries corner marks
  in the ink that contrasts best with its fill.
- **Your order, everywhere.** Drag cards to reorder them. Scroll, 3-finger swipe,
  Super+number and the slide direction of the transition all follow the order on the bar.
- **Room preview.** Hover a card to see the windows on that workspace; click one to focus
  it.
- **Window drop.** Super+drag a window onto a card to move it there.
- **Close or delete.** Close a workspace's apps and keep its card, or delete the card and
  choose where its windows go.
- **Rooms and profiles.** Save a card with its apps as a [room](#rooms), or the whole bar
  as a [profile](#profiles), and get them back in one click.
- **Transitions.** Six styles, six motion curves, speed and distance, with a live preview.
- **Careful with your data.** Settings are backed up daily, kept private to your user, and
  never passed on command lines. The widget makes no network requests.
  [More](#privacy)

## What's new in 2.0

<table>
  <tr>
    <td width="50%"><img src="screenshots/screenshot-10.png" alt="The stack list with 13 cards"></td>
    <td width="50%"><img src="screenshots/screenshot-11.png" alt="The stack grid"></td>
  </tr>
  <tr>
    <td valign="top"><b>List.</b> Scrolls past nine cards, with a ruler that shows where you are (the active card's mark in the accent colour; click the ruler to jump). <b>Type to jump</b>: <code>7 / 13</code> says where you are.</td>
    <td valign="top"><b>Grid.</b> Two columns of large tiles: the emoji, icon or number, the name and the window count. The choice is remembered.</td>
  </tr>
</table>

- **Past ten workspaces.** Cards now go up to 99 (the number keeps everything bounded;
  Super+1…0 still go to the first ten cards on the bar). Card 10 is labelled **10**, no
  longer **0**. On the bar, the stack chip shows a strip of its cards' colours, the count,
  and a small scroll wheel once there are more than ten.
- **Type to jump.** Open the stack and type part of a card's name or its number: the list
  narrows as you type, **Enter** goes there, **↑ ↓** (and **← →** in the grid) move the
  pick, **Esc** clears the search, then closes.
- **Grid view.** Switch between list and grid at the top of the stack.
- **Readable colours in any theme.** A card colour that is too close to the theme's
  background is lifted (dark themes) or deepened (light themes) until it has at least 3:1
  contrast. Text on the active card is black or white, whichever reads better, and its
  corner marks use the same ink, so the active card stands out even when its colour is
  close to the bar's.
- **Terminals come back to what they were doing.** When a room or profile is saved, a
  terminal that was running a program (an editor, a server, Claude Code) records it. When
  the room opens, the terminal shows that command and asks **Run it again? [y/N]** before
  anything runs; either way you end up in your shell in the same folder. Claude Code is
  reopened with `--resume <its session>`, so you return to the same conversation.
  [More](#rooms)
- **Window places.** Floating windows reopen at the place and size they had; tiled
  windows reopen in their order.
- **Auto-save.** Every 5 minutes, and shortly after you leave a workspace, your cards with
  apps are saved as the profile **Auto-save**, only when something changed. On by
  default; turn it off in the Profiles tab. [More](#auto-save)
- **Profiles hold up to 20 cards** (was 10).

### In 1.21

- **Setup changes are confirmed, not assumed.** Install, Remove and the **Window drop**
  switch change your Hyprland config only after a copy of every file has been made and
  compared with the original. The change counts as done only when Hyprland acknowledged
  the reload, reports no config errors and is really running the new key bindings;
  otherwise every file is put back and checked before anything is called restored.
  [More](#hyprland-integration)
- **Rooms outlive their apps.** Omarchy moved from Nautilus to Files (Folio): rooms and
  profiles saved with Nautilus now open their folders in the file manager you have, Folio
  windows are saved with their folder, and Electron apps such as Obsidian come back as
  the app instead of an empty Electron window. [More](#rooms)
- **You're told when something didn't open.** A room or profile that comes back
  incomplete says so, in the panel and as a notification, with the details in the log.
- **Reopen apps.** A profile that is already on the bar has **Reopen apps**: it starts
  whichever of its apps aren't open and leaves the bar alone.
- **Restore asks, and can be undone.** **Restore backup** needs a second press, Import
  and Restore say how they ended, and **Undo** puts back exactly what you had. Named
  cards survive a reboot's fresh start in the backups.
- **A Setup tab.** Hyprland integration, Backup and the log are on their own tab, so
  Settings is just preferences.
- **A card tells you when an app wants you.** A small light on the card (or on the
  stack chip, for a card inside it) when an app on another workspace asks for attention.
- **Fresh start, without the surprise.** When a restart clears your named cards, the
  panel says how many and offers **Bring them back**, **Keep it fresh** or **Stop
  clearing at startup**.
- **Window drop on any screen.** Dropping a window on the bar of a second monitor lands
  on the card under the pointer. (Not tried on a second monitor yet: tell us if it misses.)
- **Fixes.** The card editor always shows (and saves) the card you opened it on, also
  when you right-click another card while it is open. Deleting a room or profile takes
  two presses. A card whose apps are being closed for a profile keeps its name until
  they are gone. **+** says so when every workspace is in use.

### In 1.20

- **Arrange the stack by hand.** In the fanned-out stack, press a card and drag it up or
  down: the others step aside, and it stays where you drop it. A plain click still takes
  you there. [More](#many-cards-the-overflow-stack)
- **Safer saves.** If the open apps can't be read, a room or profile is not saved at all
  (an existing one of the same name is left as it was) instead of being saved with no
  apps. The profile button says **Update** when the name is taken.
- **Profiles bring back the right folders.** Reopening a profile onto cards that are
  already on the bar counts a terminal or file manager as open only when one is open in
  the folder it was saved in.
- **Delete waits for the move.** **Move & delete** removes the card only once its windows
  have actually moved; if one doesn't, the card is kept and the editor says so.
- **Window drop switch.** Before the Hyprland integration is installed, the switch only
  picks what **Install** will set up; once installed it changes window drop alone
  (`ws-setup drop on|off`), nothing else.

### In 1.19

<table>
  <tr>
    <td width="50%"><img src="screenshots/screenshot-7.png" alt="Overflow stack"></td>
    <td width="50%"><img src="screenshots/screenshot-8.png" alt="One container for every card"></td>
  </tr>
  <tr>
    <td valign="top"><b>Overflow stack.</b> When the cards don't all fit, the rest go into a stack chip before <b>+</b>. Click it to fan them out; click a card to go there, right-click to edit it, <b>↑</b> moves it to the front, drag a card onto the chip to stack it.</td>
    <td valign="top"><b>One container.</b> Pick a number in Settings and, with more cards than that, every card goes into the chip, which shows the active workspace's name, colour and the number of workspaces.</td>
  </tr>
</table>

- **Stable under the pointer.** Omarchy's bar reveals hidden indicators while you hover
  it; the cards used to re-fit every time. They now always leave that room free.
- **Your choice.** Turn off **Stack cards that don't fit** to get the compact chips of
  1.18 back.

Full list in the [changelog](#changelog) and the
[release notes](https://github.com/artisanv/omarchy-hud-workspaces/releases/latest).

## Screenshots

<table>
  <tr>
    <td align="center" valign="top" width="33%"><img src="screenshots/screenshot-2.png" alt="Room preview"><br><b>Room preview</b><br>Hover a card to see its windows.</td>
    <td align="center" valign="top" width="33%"><img src="screenshots/screenshot-3.png" alt="Card editor"><br><b>Card editor</b><br>Name, emoji or your own icon, colour.</td>
    <td align="center" valign="top" width="33%"><img src="screenshots/screenshot-4.png" alt="Rooms"><br><b>Rooms</b><br>A card and its apps, saved and reopened.</td>
  </tr>
  <tr>
    <td align="center" valign="top"><img src="screenshots/screenshot-7.png" alt="Overflow stack"><br><b>Overflow stack</b><br>Cards that don't fit, one click away.</td>
    <td align="center" valign="top"><img src="screenshots/screenshot-8.png" alt="One container"><br><b>One container</b><br>Every card behind the active one.</td>
    <td align="center" valign="top"><img src="screenshots/screenshot-9.png" alt="Stack settings"><br><b>Stack settings</b><br>Stack, shrink, or one container.</td>
  </tr>
  <tr>
    <td align="center" valign="top"><img src="screenshots/screenshot-12.png" alt="Type to jump"><br><b>Type to jump</b><br>Find a card by name or number.</td>
    <td align="center" valign="top"><img src="screenshots/screenshot-14.png" alt="Auto-save"><br><b>Auto-save</b><br>Your setup, kept every few minutes.</td>
    <td align="center" valign="top"><img src="screenshots/screenshot-15.png" alt="A terminal offers its program again"><br><b>Terminal programs</b><br>Asked before they run again.</td>
  </tr>
  <tr>
    <td align="center" valign="top"><img src="screenshots/screenshot-1.png" alt="Settings"><br><b>Settings</b><br>Transitions, navigation, appearance.</td>
    <td align="center" valign="top"><img src="screenshots/screenshot-5.png" alt="How to use"><br><b>How to use</b><br>The guide, inside the panel.</td>
    <td align="center" valign="top"><img src="screenshots/screenshot-6.png" alt="About"><br><b>About</b><br>Answers to common questions.</td>
  </tr>
</table>

The same stack in Catppuccin Latte, Hackerman and Tokyo Night:

![The stack grid in three themes](screenshots/screenshot-13.png)

The bar with named cards:

![HUD Workspaces bar](assets/screenshot-bar.png)

## Contents

- [Install](#install)
- [Using it](#using-it): [card editor](#card-editor-double-click-a-card) ·
  [overflow stack](#many-cards-the-overflow-stack) ·
  [closing](#closing-a-workspace-editor--close) · [custom icons](#custom-icons) ·
  [deleting](#deleting-a-workspace-editor--delete)
- [Rooms](#rooms) · [Auto-save](#auto-save) · [Profiles](#profiles) ·
  [Transition settings](#transition-settings-right-click-)
- [Hyprland integration](#hyprland-integration)
- [Settings reference](#settings-reference) · [Backup and restore](#backup-and-restore) ·
  [Privacy](#privacy)
- [`ws-step`](#ws-step) · [`ws-room`](#ws-room)
- [Troubleshooting](#troubleshooting) · [Uninstall](#uninstall) · [About](#about) ·
  [Changelog](#changelog)
- The illustrated guide as a PDF: [`docs/HUD-Workspaces-Guide.pdf`](docs/HUD-Workspaces-Guide.pdf)

---

## Install

From git (recommended):

```bash
omarchy plugin add https://github.com/artisanv/omarchy-hud-workspaces.git --enable
```

Or from a release zip / folder:

1. Copy this folder to `~/.config/omarchy/plugins/swordfish.workspaces/`
   (the folder name and the `id` in `manifest.json` must both be `swordfish.workspaces`).
2. Check the download and make the scripts executable:
   ```bash
   sha256sum -c swordfish-hud-workspaces-v2.0.0.zip.sha256   # next to the zip
   chmod +x ~/.config/omarchy/plugins/swordfish.workspaces/ws-*
   ```
3. Put the widget on the bar in place of the stock workspaces widget:
   ```bash
   omarchy bar put swordfish.workspaces
   ```
4. Restart the shell so it loads cleanly:
   ```bash
   omarchy restart shell
   ```
5. Optional, but recommended: right-click **+** → **Settings** → **Hyprland integration** →
   **Install**, so Super+number and the 3-finger swipe follow the bar and windows can be
   dropped on cards. See [Hyprland integration](#hyprland-integration).

---

## Using it

| Action | What it does |
|---|---|
| **Click** a card | Go to that workspace. |
| **Drag** a card | Reorder the bar. Cards step aside to show where it lands; the order is saved. |
| **Double-click** or **right-click** a card | Open the card editor: name, emoji or your own icon, colour, save as room, close, delete. |
| **Hover** a card | Room preview: the windows on that workspace (click one to focus it). |
| **Scroll** over the bar | Step through the cards in bar order. Wraps around by default. |
| **3-finger swipe** | Step through the cards in bar order (after the setup below). |
| **Click the stack chip** | Fan out the cards that don't fit on the bar (see [below](#many-cards-the-overflow-stack)). |
| **Click +** | Open the next free workspace (brings back a deleted one first). |
| **Right-click +** | Open the panel: **Settings**, **Rooms**, **How to use** and **About** tabs. |
| **Super+1…0** | Go to the 1st…10th card on the bar (after the setup below). |
| **Super+Shift+number** | Take the active window to that card. **+Alt**: send it without following. |
| Drag a window onto a card | Move that window to the workspace (after the setup below). |

### Card editor (double-click a card)

- **Name**: shown on the card, which widens to fit (long names end in "…").
  Leave it empty to show the number again.
- **Emoji**: search the full emoji list ("music", "code", "fire"…), or jump by category
  with the tabs above the grid (🕘 recently used, smileys, people, animals, food,
  travel, activities, objects, symbols, flags). Enter in the search box picks the first
  match. Paste any emoji into the search box to use it as-is, including skin tones and
  emoji newer than the list. **No emoji** removes it.
- **Your own icons** (the mini-card tab next to 🕘): use your own image instead of an emoji. See
  [Custom icons](#custom-icons) below. A card shows an icon *or* an emoji: picking one
  clears the other.
- **Colour**: tints the card and replaces the accent colour while that workspace is
  active. ⊘ follows the theme. Pick one of 16 swatches, or the rainbow **+** for the full
  picker: saturation/brightness square, hue strip and a hex field (`#1e90ff`). Custom
  colours you save are kept next to the swatches.
- **Save** (or Enter in the name field) keeps the changes; **Cancel**, Escape or a click
  outside discards them; **Reset** clears name, emoji and colour.
- **Save as room** keeps the changes and saves the card with its open apps as a
  [room](#rooms).

On a vertical bar, cards stay compact and show the emoji, icon or number only.

### Many cards: the overflow stack

![The stack list with 13 cards](screenshots/screenshot-10.png)

The cards only use the space up to the next thing on the bar (the clock, the indicators,
or whatever comes after this widget), so they never cover it. When they don't all fit,
named cards first shorten their names a little ("Claude-D…"; hover a card for its full
name). If that isn't enough, the cards that fit stay on the bar and the rest wait in the
**stack chip**, just before **+**: a strip of the stacked cards' colours (the active one
taller) and a count. With more than ten cards a small scroll wheel appears on it, and
while every card is in the chip the count reads like `7/13`: the card you're on, of all.

You can have up to 99 workspaces.

| Action | What it does |
|---|---|
| **Click the stack chip** | Open the stacked cards below it. Click anywhere else, or press **Esc**, to close it. |
| **Type** | Find a card by name or number: the list narrows as you type; **Enter** goes to the picked card, **↑ ↓** (**← →** in the grid) move the pick, **Esc** clears the search. |
| **Scroll** in the list | Past nine cards the list scrolls; the fades at its edges and "▾ 4 more" say there's more. The ruler on its right has a mark per card (brighter: in view; accent: the active card); click it to scroll there. |
| **List / grid buttons** | Switch between rows and a two-column grid of large tiles. Remembered (`stackView`). |
| **Click** a stacked card | Go to that workspace. |
| **Right-click** a stacked card | Open the card editor for it. |
| **Drag** a stacked card up or down | Put it somewhere else in the stack. The other cards step aside while you drag; the order is saved when you let go. |
| **↑** next to a stacked card | Move it to the front of the bar. |
| **Drag a card onto the stack chip** | Put it in the stack (it goes to the end of the order). |
| **Scroll** over the stack chip | Step through the cards, like anywhere else on the bar. |

Good to know:

- While the workspace you're on is in the stack, the chip wears that card's colour and
  emoji or icon, so the active workspace always shows.
- Stacked cards keep their place in the order: scroll, swipe and Super+number still step
  through every card, stacked or not.
- As soon as there's room again (fewer cards, shorter names), cards come back out of the
  stack on their own.
- The layout holds still under the pointer. Omarchy's bar reveals its hidden indicators
  while you hover it, which takes room next to the cards; the widget learns how much the
  first time that happens (kept in the `fitReserve` setting) and always leaves that room
  free, so cards don't jump in and out of the stack, or cover the indicators, as you move
  the pointer over the bar.
- A vertical bar has no stack: its cards are compact already.

#### One container for every card

![Every card in the container](screenshots/screenshot-8.png)

If you'd rather keep the bar short, pick a number under **Stack every card once there are
more than** (Settings → Appearance). With more cards than that, all of them go into the
stack and the chip becomes a container: it shows the active workspace's emoji or icon,
name and colour, and how many workspaces there are. Click it for the full list; drag a
workspace up or down there to arrange the list by hand, or **↑** to move it to the top. With that many cards or fewer, they sit
on the bar as usual. **Off** (the default) only stacks what doesn't fit.

#### Prefer every card on the bar?

Turn off **Stack cards that don't fit** (Settings → Appearance). Names then shorten
further and, if needed, every card becomes a compact chip with just its emoji, icon or
number, as in 1.18.

![Stack settings](screenshots/screenshot-9.png)

### Closing a workspace (editor → Close…)

Close a workspace without deleting it: **Close…** → **Yes, close apps** closes every app
on it the polite way (like Super+W; apps with unsaved work may ask first), and the card
**stays on the bar** with its name, emoji, colour and place, empty. Click it later to
work there again. Only shown when the workspace has windows. **Delete…** is still there
to remove the card.

### Custom icons

Your icons live in **`~/.config/omarchy/hud-icons/`**: SVG (best: sharp at any size),
PNG, JPG or WebP. The folder sits outside the plugin, so updating or reinstalling keeps
your icons. In the card editor they're in the **Your icons** tab: the little cut-corner
card with a picture in it, next to 🕘.

**Quickest: Add icon from file….** In the Your icons tab, click **Add icon from file…**.
The editor steps aside for the file chooser; pick an image and the editor comes back with
that icon already on the card (copied into your icon folder). Cancel the chooser and the
editor comes back unchanged. No dragging needed.

**Adding many icons: the Icon library.** In the Your icons tab, click **Icon library…**. The
editor makes way for a normal window that stays open, so you can put it next to your
file manager:

- **Drag image files into it** from Files/Nautilus (or any file manager). They're copied
  into your icon folder and highlighted. Several at once is fine.
- **Add images…** opens the file chooser instead.
- **Open folder** opens the icon folder itself.
- **Click an icon** to use it: you're back in the card editor with that icon picked and
  your other unsaved edits kept. **Back to editor** (or Escape) returns without picking.

(The card editor itself closes when you click anywhere outside it, which is why
dragging goes into the library window rather than the editor.)

New or deleted files show up right away, no refresh needed. Adding a file whose name is
already taken by a different image saves it as `name-2.svg` and so on, so nothing gets
overwritten.

**Using them**: double-click a card → Your icons tab → click an icon (or type part of its
file name in the search box and press Enter). Hover an icon to see its file name.
**Tint like text** paints the icon in the card's text colour, so a one-colour
(silhouette) icon follows the card colour and the active-card contrast like the number
does. Leave it off for full-colour icons.

Square icons with little padding look best; they're drawn at emoji size. The card and
any [rooms](#rooms) store only the file name, so renaming or deleting a file makes the
card fall back to its name or number. Use another folder with the `iconDir` setting, e.g.
`omarchy bar set swordfish.workspaces iconDir ~/Pictures/icons`.

### Deleting a workspace (editor → Delete…)

- **Empty workspace**: confirm with **Delete**, and the card is removed.
- **Workspace with windows**: each window is listed with a destination menu: any other
  card, or **＋ New workspace**. With several windows, **Move all to** sets them all at
  once. Then:
  - **Move & delete** moves the windows (without pulling you along) and removes the card
    once they've left. If a window doesn't move within a few seconds, the card is kept,
    with its name, emoji and colour, and the editor lists what's still there:
    **Try again**, or close those windows.
  - **Close apps & delete** closes the apps the polite way (like Super+W), after a
    second **Yes, close them** confirmation. Apps with unsaved work may ask to save
    first. The card is removed as soon as the last app is gone, even if the editor
    was closed in the meantime (for example by clicking an app's save dialog). If
    apps are still open after a few seconds, the editor says so: close or save them
    yourself and the card still goes once they're closed (for up to 3 minutes), or
    **Move them instead**. **Cancel** there keeps the workspace.
- If you were on the deleted workspace, you land on the card the windows went to
  (or a neighbouring card).

A deleted workspace's name, emoji and colour are cleared. It stays off the bar
unless something is on it (for example Super+3 recreates workspace 3, and its card
shows while it's in use). **+** brings deleted workspaces back for good.

## Rooms

A room is a card (name, emoji, colour) plus the apps that were open on it, so you can
rebuild a workspace in one click, for example after the fresh start on reboot.

- **Save**: double-click a card → **Save as room**. Saving again under the same name
  updates the room. If the open apps can't be read (Hyprland not answering), nothing is
  saved and a room of that name is left as it was.
- **Open**: right-click **+** → **Rooms** → **Open**. The room gets the next free workspace,
  its card appears at the end of the bar, you switch to it and its apps start there.
- **Delete**: **✕** next to the room.

Rooms reopen the apps in the same folders, and what can be read from outside them:

- **Files (Nautilus)** opens a new window **at the folder each window was showing**
  (read from Nautilus itself, one folder per window; for a window with several tabs, the
  tab matching its title).
- **Terminal** comes back **in the folder it was in**. If it was running a program (an
  editor, a server, Claude Code), that program is saved with the room. When the room
  opens, the terminal shows the command and the folder and asks **Run it again? [y/N]**:
  **y** runs it, anything else (Enter too) doesn't; keys typed before the question don't
  count. Either way you're left in your shell afterwards, and Ctrl-C stops the program,
  not the terminal. A
  program that is no longer installed is reported, not run. Claude Code is saved as
  `claude --resume <session>`, so you return to the same conversation (the session is
  read from Claude Code's own record of its running process,
  `~/.claude/sessions/<pid>.json`, and only for a terminal whose title is that session's
  name). The scrollback is not brought back. Supported terminals: foot, Alacritty,
  Ghostty, Kitty, Konsole, xterm, GNOME Terminal and Ptyxis; others reopen in their
  folder without the program. **A command line that looks like it holds a secret** (a
  word such as password, token, secret, key, auth, cookie or credential, a
  `user:password@` address, or `-p<password>`) is never saved, and neither is one
  longer than 16 KB; that terminal reopens in its folder only. Two terminals of one app running the same program can't
  be told apart, so neither is saved with it rather than guessing.
  GNOME Terminal windows all share one process, so the folder comes from the
  window title (`user@host:~/path`, the default), or, when a program has changed the
  title, from the shell sitting in a folder that a Files window in the same room shows,
  the usual "open a terminal here" setup.
- **Browser** opens a new window (with its own session restore, if set). Tabs are the
  browser's to restore: turn on "Continue where you left off" in it.
- **Window places.** A floating window goes back to the place and size it had; tiled
  windows come back in their order and Hyprland tiles them.
- **Flatpak apps** are reopened with `flatpak run`.

Example: a workspace with Files in `~/Projects/site` and a terminal running
`npm run dev` there, saved as a room, reopens as Files at `~/Projects/site` plus a
terminal in `~/Projects/site` that asks whether to run `npm run dev` again.
Rooms are never cleared by the fresh start on reboot.

The list shown by **Commands** (and before an imported room or profile first runs)
includes the program each terminal will offer, as
"Then asks, in the terminal, to run: …". The program is part of what goes on record, so
a room whose terminal program changed asks again like any other changed command.

### Auto-save

With **Auto-save** on (Profiles tab, on by default), the cards that have apps are saved
as the profile **Auto-save**: their names, emoji, colours, apps, folders, terminal
programs and window places. It runs every 5 minutes and 15 seconds after you switch
workspace, but only reads your windows when the set of apps changed (or half an hour
has passed), and only writes when the result differs from what is saved. Open it like
any profile after a crash or a reboot. Only the latest version is kept; the daily
settings backup (Setup → Backup) holds older ones. The first time it saves after the
shell starts, the Auto-save it found is kept aside as **Auto-save (before)**, so a fresh
start after a crash or reboot never replaces the setup you want back. It waits while a
room or profile is opening, and for a minute after, and never writes over a profile of
yours that happens to be called "Auto-save". It was read from your own windows, so its
commands are on record and it opens without asking. It holds the first 20 cards that
have apps.

## Profiles

A profile is a whole deck: several cards, in bar order, each with its name, emoji or icon,
colour and apps, saved as one thing. Opening it gives you exactly that bar back.

- **Save**: right-click **+** → **Profiles**. Pick the cards to include (cards with apps or
  a label start picked; click a card to toggle it), type a name and press **Save**. Saving
  again under the same name updates the profile (the button then says **Update**). If the
  open apps can't be read, nothing is saved and the existing profile stays as it was.
- **Open**: **Open** next to the profile. Its cards take the bar, in the saved order, and
  their apps start on them; you land on the first one. Empty cards that aren't in the
  profile are removed. If other cards still have apps open, you're asked first:
  - **Close apps**: those apps are asked to close (as with Super+W; unsaved work prompts
    as usual) and each card goes once its last window is gone.
  - **Keep them**: those cards stay, after the profile's cards.

  When one of the profile's cards is already on the bar, only its missing apps start. A
  terminal or file manager counts as already open only when one is open in the folder it
  was saved in, so a terminal somewhere else doesn't stop the saved one from coming back.
- **One at a time, never twice**: the profile on the bar is marked **● Active**. While all
  its cards are on the bar its button says **On** and is locked, so it can't be opened a
  second time. Its cards stay its own even if you rename or recolour them. If you delete
  one of its cards, the button says **Restore** and brings back only that card and its
  apps. Open is also locked while a profile is still starting its apps. If two identical
  cards are ever on the bar, the profile refuses to open and tells you which one to delete
  instead of guessing. Opening a different profile replaces the active one, even when its
  cards are already on the bar (they are reused, never copied); saving a profile makes it
  the active one.
- **Delete**: **✕** next to the profile.

Example: cards 🧑‍💻 Code (Files + terminal in `~/Projects/site`), 🎵 Music (Spotify) and
💬 Chat (Signal), saved as "Work". After a reboot, open "Work" and the bar is exactly
those three cards with those apps, nothing else.

Each card in a profile is stored like a room, so the same rules apply to what comes back
(folders yes, contents no). A profile holds up to 10 cards; the workspaces it uses are
the free ones (no windows) from 1 upward, and Super+number follows the bar, so Super+1 is
the profile's first card. Profiles are never cleared by the fresh start on reboot.

### Transition settings (right-click +)

**Transition**: how one workspace gives way to the next.

| Transition | Look |
|---|---|
| Glide | Slides part of the way while fading through. |
| Slide | Full slide, like turning pages. |
| Rise | Vertical glide with a fade. |
| Lift | Full vertical slide. |
| Crossfade | Dissolve, no movement. |
| Instant | No animation. |

**Motion**: the easing curve, combinable with any transition.
Smooth · Snappy · Bouncy (overshoots and settles) · Gentle · Ease in-out · Linear.

**Duration**: 100–1500 ms, slider (the value shows while you drag; it saves on release).

**Slide distance**: 5–100 % of the screen, for Glide and Rise.

**Navigation**
- *Natural swipe*: on, swipe left goes to the card on the right (like natural scrolling).
  Off, swipe right goes to the card on the right.
- *Swipe wraps around*: past the last card, continue from the first.
- *Scroll wraps around*: the same for the mouse wheel over the bar.

**Appearance**
- *Bold active card* (on by default): the card of the workspace you're on is filled
  solid with its colour (or the theme accent), with high-contrast text, a thicker edge
  and a soft glow. Off: the original subtle outline.

**Startup**
- *Fresh start after reboot* (on by default): after every reboot or power-off the
  cards go back to default: workspaces 1–5, in order, numbered, with no names, emoji,
  colours or deleted workspaces. Restarting the shell or reloading Hyprland doesn't
  count; only a new boot does. Transition and swipe settings are always kept.
  Turn it off to keep your cards across reboots.

**Preview** hops to a neighbouring card and back so you can see the result.
Every change applies immediately and survives restarts.

Slides always move the way you travel along the bar: going to a card on the right
enters from the right. (Hyprland on its own slides by workspace *number*, which runs
backwards once the bar is reordered; this plugin corrects that for clicks, scrolling and
swipes. Super+number shortcuts can't know the bar order, so they slide by number.)

---

## Hyprland integration

Three things need Hyprland's side, not just the bar:

- **Number keys**: stock Omarchy binds Super+number to workspace numbers, which stop
  matching the bar once cards are reordered or deleted. With the integration, Super+1 is
  the first card on the bar (Shift: move the window there; Shift+Alt: move it without
  following). Past the last card a key falls back to that workspace number. **Keys follow
  the bar** (Settings → Navigation) switches this off without uninstalling.
- **Touchpad swipe**: the 3-finger swipe steps through cards in bar order instead of by
  number. Direction and wrap-around are in Settings. The switch happens when the swipe
  completes, with your chosen transition.
- **Window drop** (optional): Super+drag a window onto a card to move it there. Only real
  window drags count: dragging a tab, text or a file inside a window up to the bar does
  nothing. The **Window drop** switch in Setup changes nothing on its own until the
  integration is installed: it picks whether **Install** includes window drop. Once
  installed, it turns window drop on or off by rewriting only the generated file
  (`ws-setup drop on|off`).

**Install** it from right-click **+** → **Setup** → **Hyprland integration**, or from a
terminal:

```bash
~/.config/omarchy/plugins/swordfish.workspaces/ws-setup install            # all three
~/.config/omarchy/plugins/swordfish.workspaces/ws-setup install --no-drop  # without window drop
~/.config/omarchy/plugins/swordfish.workspaces/ws-setup drop off           # window drop off (installed only)
~/.config/omarchy/plugins/swordfish.workspaces/ws-setup status             # what's set up (JSON)
~/.config/omarchy/plugins/swordfish.workspaces/ws-setup remove             # stock behaviour back
```

What it changes, all under `~/.config/hypr/` and all undone by **Remove**:

- writes `hud_workspaces.lua` (generated; don't edit it),
- adds one marked block at the end of `hyprland.lua`:
  ```lua
  -- >>> HUD Workspaces (managed by ws-setup) >>>
  pcall(require, "hypr.hud_workspaces")
  -- <<< HUD Workspaces <<<
  ```
- comments out the stock `hl.gesture({ … action = "workspace" })` line in `input.lua`
  inside the same kind of markers (two swipes on the same fingers would fight).

**Nothing is changed without a way back, and nothing is called done until Hyprland
confirms it.** `install`, `drop` and `remove` all run the same five steps:

1. **Preflight.** Only one run at a time (a lock). Hyprland must answer and its config
   must have no errors already, so a later error can only come from this change. If not:
   nothing is changed. (**Remove** is the exception: errors that are already there don't
   block the way out, only new ones do.)
2. **Verified backup.** Every file that may change is copied to
   `~/.config/omarchy/hud-workspaces/backups/` and each copy is compared byte for byte
   with its original. If a copy can't be made or doesn't match: nothing is changed. The
   last 20 copies are kept, and always the first copy of each file (what it looked like
   before HUD Workspaces touched it).
3. **Edits.** Each file is replaced in one step (a temporary file, then a rename), so a
   file is never left half-written. A symlinked config keeps its link (see
   [links](#links-and-files-that-arent-ws-setups) below). Inside the marked
   blocks only the lines `ws-setup` wrote are ever removed: a block whose end marker was
   edited or deleted can't take the rest of your file with it. A file that something
   else changed while `ws-setup` was running (you in an editor, another tool) is never
   written over: the run stops and that file is left exactly as it is.
4. **Confirmation.** Hyprland must acknowledge the reload, report no config errors, have
   run the generated file to its end *in that reload*, and its live key bindings must be
   the ones just written. (The loader line uses `pcall`, which would hide an error from
   the config check, so `ws-setup` asks Hyprland directly whether the file finished.)
5. **Commit.** Only then are the chosen options remembered and success reported.

If step 3 or 4 fails, or the run is interrupted (Ctrl+C, a shell restart), every file is
put back and compared with its copy, and Hyprland must be running what it ran before. The
message says exactly where things stand: *restored and checked* (exit 1), or which file
needs a look and where its copy is (exit 4). The way back undoes only what `ws-setup`
itself wrote: a file that holds something else by then (an edit made during the run)
keeps that edit and is named, with the path of the copy from before. Exit 5 means the change is live and
confirmed but the remembered options couldn't be saved. The panel shows the same message
and the switch only moves once the change is confirmed. A mistyped option (`--nodrop`)
is refused instead of installing something else.

If you pasted the snippets from an earlier version of this README (1.7 to 1.14) into
`bindings.lua` / `input.lua`, **Install** takes them out, since the managed file does
their job. It only removes lines that are exactly the published text, one after another:
`ws-setup` carries those blocks word for word and compares whole lines. A snippet you
changed, or wrote your own lines into, is yours: Install stops, changes nothing and
asks you to delete it yourself; **Remove** carries on, leaves it where it is and says
so (a changed keys snippet goes on binding Super+number until you delete it). Your own
binds that call `ws-step` are left alone. The same goes for everything else `ws-setup`
did not write: a stock swipe line you commented out by hand gets no markers and is not
switched back on by Remove, and a post-update hook you edited is neither replaced nor
deleted (it says so). If you delete the plugin without running **Remove**, the generated file notices and
binds nothing, so your keys and swipe go back to stock instead of breaking.

#### Links and files that aren't `ws-setup`'s

`ws-setup` deletes only what it can show to be its own:

- **Remove** deletes `hud_workspaces.lua` only when it is a plain file holding exactly
  what `ws-setup` writes, and neither it nor a folder on the way to it is a link. If
  the file is a **link** (a dotfiles setup that keeps the real file elsewhere), neither
  the link nor what it points at is deleted; if `~/.config/hypr` or a folder above it
  is a link, nothing is deleted from it; if the file was **edited**, it isn't deleted
  either. In each case Remove still takes the loader line out, succeeds and says what
  it left alone; nothing loads that file any more, and you can delete it yourself. (A
  later Install would replace an edited file whose first line is still `ws-setup`'s,
  keeping a copy in the backups folder.)
- **Install** and **Window drop** write through such a link, so it stays a link, but
  only over a file whose first line is `ws-setup`'s own (or an empty file, or no file).
  Something else under that name, or behind a link of that name, is not replaced: the
  run stops before changing anything and asks you to move it away.
- The **post-update hook** is replaced or deleted only while it is a plain file holding
  exactly what `ws-setup` wrote; an edited hook, or a link, is left as it is. The
  remembered options (`setup.json`) are never written through a link.
- The one delete that can go through a link is on the **way back from a failed run**:
  if nothing was there before the run (a link of that name pointing at nothing, or no
  file yet in a linked folder) and the run created the file, that file is taken away
  again, and only while it still holds exactly what the run wrote.

**After an Omarchy update**: updates can rewrite the Hyprland config. The widget checks
a few seconds after the shell starts and, if the integration was changed, sends a
notification and shows **Re-apply** in Setup (also when the files are right but Hyprland
isn't running them). To have it re-applied automatically
after every update instead, install with `--auto-reapply` (adds
`~/.config/omarchy/hooks/post-update.d/hud-workspaces.hook`; it edits your Hyprland
config without asking, which is why it's opt-in). **Install** / **Re-apply** from the
panel leave that choice as it is; `ws-setup install --no-auto-reapply` removes the hook.

---

## Settings reference

Everything is stored on the widget's entry in `~/.config/omarchy/shell.json` and can also
be set from a terminal, e.g. `omarchy bar set swordfish.workspaces transition slide`.

| Key | Values | Default |
|---|---|---|
| `order` | bar order, JSON list of workspace numbers | `[1,2,3,4,5]` |
| `labels` | per-workspace `name` / `emoji` or `icon` + `iconTint` / `color` (JSON) | none |
| `iconDir` | folder for [custom icons](#custom-icons) | `~/.config/omarchy/hud-icons` |
| `hidden` | deleted workspaces, JSON list of numbers | `[]` |
| `kept` | closed workspaces whose cards stay while empty, JSON list of numbers | `[]` |
| `transition` | `glide` `slide` `verticalglide` `vertical` `fade` `none` | `glide` |
| `transitionCurve` | `smooth` `snappy` `bouncy` `gentle` `easeinout` `linear` | `smooth` |
| `transitionDuration` | 100–1500 (ms) | `400` |
| `transitionDistance` | 5–100 (%) | `20` |
| `swipeNatural` | `true` / `false` | `true` |
| `wrapSwipe` | `true` / `false` | `false` |
| `wrapScroll` | `true` / `false` | `true` |
| `keysFollowBar` | `true` / `false`: Super+number by bar position | `true` |
| `activeStyle` | `solid` / `outline` | `solid` |
| `overflow` | `stack` / `shrink`: what happens to cards that don't fit | `stack` |
| `stackAfter` | 0–10: with more cards than this, every card goes into the stack (`0` = off) | `0` |
| `resetOnBoot` | `true` / `false`: default cards after each reboot | `true` |
| `rooms` | saved rooms (JSON list), see [Rooms](#rooms) | `[]` |
| `profiles` | saved decks (JSON list of `{name, rooms}`), see [Profiles](#profiles) | `[]` |
| `activeProfile` | internal: the profile on the bar and its workspaces (JSON) | |
| `recentEmoji` | recently used emoji (JSON list, newest first) | `[]` |
| `recentColors` | recently used custom colours (JSON list) | `[]` |
| `lastBoot` | internal: the boot the widget last saw | |
| `stackView` | `list` / `grid`: how the stack opens | `list` |
| `autoSave` | `true` / `false`: keep the cards with apps as the profile "Auto-save" | `true` |
| `fitReserve` | internal: room (px) kept free for the bar's hover-revealed indicators | |

Numbers and booleans need `--json`, e.g. `omarchy bar set swordfish.workspaces transitionDuration 600 --json`.

Stored data is bounded when read: labels only for workspaces 1–10 with short strings, at
most 50 rooms of 30 apps, 20 profiles of 10 cards, 32 recent emoji/colours. All writes to `shell.json` go through
one queue, so two quick edits can't overwrite each other.

## Backup and restore

Omarchy updates rewrite `~/.config/omarchy/shell.json`, and `omarchy refresh shell` resets
it, which can wipe every name, colour, room and preference in one go. So after every
change the widget copies its settings to `~/.config/omarchy/hud-workspaces/backups/`
(`latest.json`, plus one file per day for the last 14 days that had cards or rooms). When
a backup would replace named cards with a bar that has none (the fresh start after a
reboot does that), the named ones are kept aside in `before-reset.json`.

- **Restore backup** (Setup → Backup) brings back the newest backup that has your named
  cards (else your rooms or profiles). It asks first: the button turns into **Confirm
  restore**. The widget also notices when your rooms have vanished but a backup has them,
  and says so in a notification and in Setup.
- **Export** writes `~/hud-workspaces-settings-<date>.json`; **Import…** applies one (for
  another machine, or before reinstalling). Only known settings are imported, each
  type-checked. Rooms and profiles from a file are marked as imported: each shows every
  command it would start and asks before it first runs (see Rooms). No setting can say
  that a room was confirmed: that is recorded apart from the settings, and no import,
  restore or undo touches it.
- **Undo** (shown for a day after an import or restore) puts back exactly what you had
  before it. The copy it uses is made first: your current settings are written to
  `before-import.json` together with a checksum of the change they belong to, moved
  into place, read back and checked. Only then is anything replaced; if the copy can't
  be committed, nothing is. If replacing then fails, or the run is cut short, the
  earlier copy is put back. Undo writes back exactly what the copy holds, with no
  filter in between, and checks the result against the copy before it goes in. One
  settings change runs at a time (a lock). The panel shows what `ws-settings` reported
  and adds nothing of its own, so Undo is only ever mentioned when that copy exists.
- From a file, the icon folder (`iconDir`) is only taken when it is a plain absolute
  path or `~/…`; the widget itself also accepts nothing else and opens it as a
  `file://` address.

From a terminal:
`ws-settings backup | export [file] | import <file> | restore | undo | status`.

## Privacy

Rooms and profiles hold folder paths and window titles, so HUD Workspaces keeps them
private to your user:

- **Nothing of a room on command lines.** Command-line arguments can be read by every
  local user (`ps`), so the widget saves its settings inside the shell (no `omarchy bar
  set` processes) and hands rooms to `ws-room` on stdin; `ws-room` does not take a room
  as an argument at all. Inside `ws-room`, commands, folders and titles are handled
  with shell builtins and by `jq` reading stdin (never `jq --arg`), for the command
  list you review as much as for the launch. Hyprland isn't handed them either: an
  app's folder and command are written to a file only you can read
  (`$XDG_RUNTIME_DIR/hud-workspaces/`, folder `700`, file `600`), and Hyprland is asked
  to start `ws-room spawn <that file>`, which reads the file, deletes it and becomes
  the app. (Hyprland starts things through `sh -c "<line>"`, so anything in that line
  would show in `ps` until the app is up; now the line holds the helper and the file's
  name.) A file whose start never happened is cleared by a later launch, once it is
  two minutes old, and at logout with the rest of that folder.
  `ws-settings` edits `shell.json` directly from a private temp file. The tests record
  the arguments of the commands `ws-room` starts while it previews, checks and launches
  rooms, and what Hyprland is asked to run, and check that none carries a room's
  command or folder.
- **Private files.** Backups (`~/.config/omarchy/hud-workspaces/backups/`, folder `700`,
  files `600`), exports (`600`, also over a file that was there before), the log and the record of confirmed commands
  (`~/.local/state/hud-workspaces/`) are only readable by you; backups and logs made by older versions are fixed on the next write.
  `shell.json` keeps the permissions it has.
- **Terminal programs.** To see what a terminal runs, `ws-room` reads `/proc` for that
  terminal's own child processes (their command line, folder and the terminal's
  foreground process), and for Claude Code the one small session record of that running
  process. Nothing else of theirs is read. When a room reopens, the program goes to the
  terminal in a private file (`resume.XXXXXX`, same folder and rules as above), which
  `ws-room resume` reads and deletes before it asks you; the terminal's command line
  holds only that file's name. A file that isn't in the private folder, or isn't yours,
  is refused.
- **Text is only text.** Window titles, app names and card, room and profile names are
  always shown as plain text, so a title containing HTML (for example an `<img>` tag
  pointing at a web address) is displayed as written and never loads anything.
- **What stays visible:** an app a room starts runs with its normal command line (for
  example `nautilus --new-window ~/Projects/site`), exactly as if you had opened it
  yourself from a launcher. The name of a file you pick yourself (a settings file to
  import, an image to add as an icon) is handed to the tool that reads it, as any file
  manager would.

## `ws-step`

The script that does the switching, usable from keybindings too:

```
ws-step next|prev [--wrap]   neighbouring card in bar order
ws-step swipe left|right     what the touchpad gestures call
ws-step goto <id>            a specific workspace, sliding from its side of the bar
ws-step slot <n>             the n-th card (Super+n)
ws-step move <n>             move the active window to the n-th card and follow it
ws-step move-silent <n>      same, without following
ws-step apply                re-apply the saved transition
ws-step preview              hop to a neighbour and back
```

Example: Super+Alt+Right / Left through the bar in `~/.config/hypr/bindings.lua`
(`o.bind` runs a command string):

```lua
local ws_step = os.getenv("HOME") .. "/.config/omarchy/plugins/swordfish.workspaces/ws-step"
o.bind("SUPER + ALT + RIGHT", "Next card", ws_step .. " next")
o.bind("SUPER + ALT + LEFT", "Previous card", ws_step .. " prev")
```

---

## `ws-room`

Captures and reopens rooms; the widget calls it, but it works from a terminal too:

```
ws-room capture <workspace>          print the apps on a workspace as JSON
ws-room launch <workspace> [-]       switch there and start the apps given on stdin
ws-room capture-deck <ws>...         capture several workspaces: {"<ws>": [apps]}
                                     (all or nothing: exits 1 with no output if any fails)
ws-room launch-deck [-]              open several rooms at once, from stdin: [{"ws": 3, "apps": [...]}]
ws-room check [-]                    show what each app would be started with (runs nothing)
ws-room preview [-]                  the same rooms launch-deck takes: what would run, and
                                     what is saved, in full, with each terminal's program
                                     (runs nothing)
ws-room resume <file>                used by a reopened terminal: show its saved program,
                                     ask, run it on yes, then start your shell
```

The JSON is read as one line from stdin (`-`, the default), e.g.
`ws-room check - < room.json`. It is not taken as an argument (that would make the
room readable to other users in `ps`): `ws-room` refuses and says so.

`launch` and `launch-deck` end with one line of JSON, `{"started": 2, "skipped": 1, "late": 0}`
(apps started, apps that couldn't be, windows that never showed up); the widget uses it
to tell you when a room didn't come back whole.

A room can outlive the apps it was saved with. A file manager that is no longer installed
has its folder opened in the one that is (the default for folders, e.g. Folio); a room
saved as a bare runtime (`electron` alone, as Obsidian's process shows itself) is started
through the app's desktop entry, found by its window class.

Rooms are stored commands, so they're handled as data: each app is saved as an argument
list (never a shell string), every argument is quoted when it starts, the program must
exist, and `flatpak run` only takes a plain app id. Rooms saved by versions before 1.15
are converted when opened (split into words, nothing executed).

**Commands** on a room or profile lists everything it starts, in full: each command
with every argument and the folder it starts in, card by card for a profile. Nothing
is cut. The list comes from `ws-room preview`, which uses the launch's own code and
limits, so it is what would run. What runs here today is not always what is saved: a
file manager that is gone has its folder opened with the one that is installed, a
folder that no longer exists is replaced by your home folder, and an app saved as a
bare runtime is started through its desktop entry. Wherever that is so, the list also
shows the saved command (**Saved as**, every word), the saved folder (**Saved folder**)
and the app whose desktop entry is used, because the saved one is what runs once this
computer has it again.

**What opens without asking.** A room or profile is stored commands, so it opens
straight away only if exactly those commands are *on record on this computer*: they
were saved here from your own open windows (**Save as room**, **Save profile**), or
they were shown in full here and you pressed **Run these commands**. The record is kept
by content, one entry per card (all of its apps, every field), in
`~/.local/state/hud-workspaces/confirmed.json`. It is not a setting: it is never
exported, imported, restored or undone, and nothing in a settings file can add to it or
stand in for it, whichever version of the widget brought that file in.

Everything else asks first. Its button says **Review…** and the row says *Imported ·
asks first* (it came in through **Import…**) or *Not confirmed · asks first*
(anything else whose commands aren't on record: a room from a restored backup, one
edited in `shell.json` by hand, and, once, **every room and profile saved before
1.21.3**, because those versions kept no record of where a room came from, so one you
saved yourself can't be told from one an import brought in). Pressing **Review…** runs
nothing: it shows that full list, and only **Run these commands** starts it (once;
after that it opens like any other). The confirmation is for exactly what was shown: if
the saved data changed in between, the list is shown again, and a room whose commands
change later asks again. One whose commands are too long to show in full can't be
opened at all. Saving a room or profile again from your own cards replaces it with one
that is on record. Line breaks, direction overrides and zero-width characters in a
name, folder or command are shown as their codes (`\u202e`), so the list can't be made
to read differently from what it holds. Confirming covers the saved command and folder
as well as what stands in for them today. If the record is deleted, everything asks
again once the shell has restarted; one that can't be read counts as empty, and the
next confirmation sets it aside as `confirmed.unreadable.json` instead of writing over
it. The record holds the 400 entries recorded last; the ones your saved rooms and
profiles use are recorded again with every new one, so only entries nothing uses any
more drop off.

## Troubleshooting

- **Workspaces missing from the bar**: the `id` in `manifest.json` must be
  `swordfish.workspaces`, matching the bar entry. Check
  `journalctl --user -b | grep "Plugin widget"` for load errors.
- **Changes to the plugin files don't show, or the widget acts oddly after editing**:
  the shell's live reload doesn't always recover. Run `omarchy restart shell`.
- **Transitions reset after `hyprctl reload`**: the widget re-applies them automatically;
  if not, run `ws-step apply`.
- **Emoji look monochrome or missing**: install `noto-fonts-emoji`.
- **Super+number or swipe went back to stock after an update**: Setup → Hyprland
  integration → **Re-apply** (or `ws-setup reapply`). Check **Keys follow the bar** is on.
- **Install, Remove or Window drop says it failed**: nothing was left half-done; the
  message says whether your previous config is back and checked. "Your Hyprland config
  already has errors" means fix those first (`hyprctl configerrors`).
- **Something silently doesn't work**: Setup → **Open log**
  (`~/.local/state/hud-workspaces/log`).
  ws-step, ws-room, ws-setup, ws-settings and the widget all write failures there
  (Hyprland refusing a call, a room app that couldn't start, a bar API that changed).
- **Settings gone after an update**: Setup → Backup → **Restore backup**.
- **A room says an app couldn't be started**: the program it was saved with is gone. Save
  the room again with the app you use now (same name replaces it).
- **A room's app opened on another workspace**: the room waits 20 seconds for each app's
  window; a slower app lands wherever you are when it finally opens.

## Uninstall

1. Undo the Hyprland integration: Setup → Hyprland integration → **Remove**, or
   `~/.config/omarchy/plugins/swordfish.workspaces/ws-setup remove`. If
   `~/.config/hypr/hud_workspaces.lua` is a link, sits in a linked folder or was edited,
   Remove leaves it (and says so); delete it yourself.
2. Put the stock widget back: in `~/.config/omarchy/shell.json`, change the bar entry
   `"id": "swordfish.workspaces"` to `"id": "omarchy.workspaces"` (its other keys can go).
   Export your settings first if you might come back.
3. Delete `~/.config/omarchy/plugins/swordfish.workspaces/` and run `omarchy restart shell`.
   Optionally delete `~/.config/omarchy/hud-workspaces/` (backups), `~/.config/omarchy/hud-icons/`
   (your icons) and `~/.local/state/hud-workspaces/` (log, record of confirmed commands).

## About

**HUD Workspaces** by **Nasser Al-Ostath · [200bps.ai](https://200bps.ai)** ·
Instagram [@200bps.ai](https://instagram.com/200bps.ai)

Built because I wanted workspaces I can name, colour and arrange like cards on a desk,
and get back to in one click.

Released under the MIT licence (see `LICENSE`): free to use, change and share, as long as
the credit stays. The 200bps.ai logo in `assets/` is the author's brand and is not covered by
the MIT licence; keep it with this plugin, or remove it from your own fork.

---

## Changelog

- **2.0.0**: **More than ten workspaces** (up to 99): a colour strip, count and scroll
  wheel on the stack chip; the stack list scrolls with a ruler, finds cards as you type
  (name or number) and has a grid view; card 10 is labelled 10. **Rooms restore more**:
  a terminal's running program is saved and offered again, with a yes/no question in the
  terminal before it runs (Claude Code resumes its conversation); floating windows get
  their place and size back. **Auto-save** keeps the cards with apps as the profile
  "Auto-save", only when something changed, with a switch in the Profiles tab.
  **Theme-safe colours**: card colours are adjusted to at least 3:1 contrast against the
  theme's background, text on the active card picks black or white by contrast, and the
  active card has corner marks. Profiles hold up to 20 cards. Privacy unchanged: the
  program a terminal reruns travels in a private file, never on a command line, and is
  part of the command record an imported room must be confirmed against. Tests: 420.

- **1.21.4**: Two points from the marketplace review of 1.21.3, and what an
  independent review of the fix found beside them. **A room's commands and folders no
  longer reach any process's arguments but the app's own.** While building the list you review, `ws-room
  preview` handed the saved and resolved commands and folders to `jq` as arguments,
  where other local users could read them in `ps`; they now go through stdin. The
  launch had the same weakness one step later: Hyprland starts an app through
  `sh -c "cd <folder> && exec <command>"`, which showed in `ps` until the app was up.
  Now the folder and command wait in a private file and Hyprland is asked to start
  `ws-room spawn <file>`, which reads it, deletes it and becomes the app. That also
  retires the socket connection and its `hyprctl`-arguments fallback for systems
  without `python3`. Fixed the same way: the folder for a stand-in file manager,
  folder names while a room is saved (`basename <path>`), and app ids looked up in
  desktop entries. `ws-room` no longer accepts a room as an argument at all.
  **Remove no longer deletes anything through a link.** `ws-setup remove` followed a
  linked `hud_workspaces.lua` and deleted the file behind it, which in a dotfiles setup
  is your own copy. It now deletes that file only when it is a plain file holding
  exactly what `ws-setup` writes and neither it nor a folder on the way to it is a link;
  otherwise it is left alone and named, and nothing loads it any more. A link that
  points nowhere no longer blocks Remove. Also: Install and Window drop no longer
  replace a file of that name that `ws-setup` didn't write; a linked post-update hook
  and a linked `setup.json` are never written through; `ws-settings` no longer clears
  leftover temporary files beside `shell.json` by name pattern (only the exact file a
  killed run wrote down), puts its daily backup in place by a rename, and `export`
  refuses to write through a link and is private even over an existing file; the
  "config changed" notice no longer falls back to a flag file in `/tmp`. 64 new tests,
  including ones that record the arguments of the commands started during a preview, a
  check and a launch.
- **1.21.3**: One point from the marketplace review of 1.21.2: rooms and profiles
  imported with an earlier version carried no mark, so they could still open without
  their commands being shown. **Opening without asking no longer depends on anything
  the settings say.** A room or profile opens straight away only if exactly its commands
  are on record on this computer: saved here from your own windows, or shown in full
  and confirmed with **Run these commands**. The record
  (`~/.local/state/hud-workspaces/confirmed.json`, written only by `ws-settings
  confirm`) is by content and apart from the settings; import, restore, undo and the
  widget's own save can't write it, and a field inside a room can't stand in for it.
  Everything not on it asks first, with the full list. **After updating, each room and
  profile you already had asks once** (*Not confirmed*), your own included:
  earlier versions kept no record of where a room came from. The *Imported* mark stays
  as a label and still asks by itself. **The list shows what is saved, not only what
  runs today:** where a stand-in runs (another file manager, your home folder for a
  folder that is gone, a desktop entry for a bare runtime), the saved command, folder
  and app id are shown too, since they are what is confirmed and what runs once this
  computer has them. An imported icon folder can't be inside the widget's own folders.
- **1.21.2**: Three points from the marketplace review of 1.21.1, and what a second
  review of those fixes found. **Setup keeps outside edits:** `ws-setup` remembers what
  each file held (and where it really was) when it copied it and after each of its own
  writes; a file that holds anything else, or was swapped for a link, is never written
  over, neither by an edit nor by the way back, and is named with the path of its copy.
  The way back deletes only temporary files it made itself. Old README snippets are
  removed only when they match the published text line for line; a changed one is left
  alone (Install stops and says why; Remove carries on and says so). A stock swipe line
  commented out by hand is no longer adopted, and an edited post-update hook is neither
  replaced nor deleted. **Undo copy first:** import, restore and undo commit and check
  the copy Undo uses, tied to that change by a checksum, before any setting is
  replaced; a failed or interrupted run puts the earlier copy back; Undo writes back
  exactly what the copy holds (before, values the import filter would not take, or a
  very long list, could be lost); one change at a time; the panel no longer adds an
  Undo sentence of its own. **Imported rooms and profiles ask first:** each is marked on
  import, shows every command in full (`ws-room preview`, the launch's own code and
  limits) and runs only after **Run these commands**; **Commands** shows the same full
  list for your own rooms and profiles, replacing the shortened tooltip. An imported
  icon folder must be a plain path. `ws-setup` and `ws-settings` now also need
  `sha256sum` (coreutils), `ws-settings` also `flock`.
- **1.21.1**: Theme colours are read as `Commons.Color` (with `import qs.Commons as
  Commons`): Qt 6.12 has a `Color` type of its own that takes the bare name, which the
  marketplace's compatibility check flags. No change in behaviour or looks; a test keeps
  bare `Color.` out.
- **1.21.0**: **Setup, second review:** the confirmation also proves the
  generated file ran to its end in that reload (Lua's `package.loaded`, cleared before
  the reload), so a same-options reinstall or an error hidden by the loader's `pcall`
  can't pass; a lock allows one run at a time; an interrupted run rolls back; old pasted
  snippets are recognised by their own lines only and removed only line by line; "restored"
  also needs Hyprland to run what it ran before; a damaged end marker can't take the rest
  of a file; a stock swipe line that came back is switched off; hand-pasted lines that
  can't be removed stop the install with the reason; a plain install keeps a hook you
  opted into (`--no-auto-reapply` removes it); unknown options are refused; `remove`
  works when the config already has errors; the first copy of each file is never pruned
  and a run that changed nothing leaves no copies. `ws-settings apply` fails on invalid
  input instead of reporting a save, keeps a linked `shell.json` a link, and checks the
  copy it keeps before a reset; an import names the programs its rooms start; `ws-step
  goto` takes a number only. **Also:** attention light on cards and the stack chip (Hyprland's
  urgent flag); a fresh start reports what it cleared and offers it back; room and
  profile cards on 6-10 stay on the bar before their apps open; **Keep the card** while
  "Close apps & delete" is waiting; a window drop is tested in its own screen's
  coordinates; saves can no longer queue behind a helper that hangs (45 s limit) and
  wait for the fallback writer on shells without `updateEntryInline`; one `ws-step
  apply` per burst of setting changes; the bar is measured less often when nothing moves. **Setup changes are transactional** (marketplace review): `ws-setup install`,
  `drop` and `remove` need a backup of every file that compares equal to its original
  before anything is edited, replace files in one step each, and only commit (remembered
  options, hook, the "done" message) after Hyprland acknowledged the reload, reports no
  config errors and its live bindings match what was written; otherwise every file is
  put back and compared before "restored" is reported, with distinct exit codes (1
  nothing changed or restored and checked, 4 needs a look, 5 live but options not
  saved). `status` gains `active` (is Hyprland running what the files say). Pruning old
  config copies no longer deletes the settings backups kept in the same folder. There
  is no switch to skip the reload check; the tests run against a stand-in Hyprland.
  **Rooms outlive their apps:** a missing file manager's folder opens in the installed
  one (Nautilus → Folio), Folio windows are captured with their folder, bare Electron
  runtimes are started through the app's desktop entry, and every launch reports
  `{"started", "skipped", "late"}` so the widget can say what didn't open. **Reopen
  apps** tops up a profile already on the bar; a window whose folder can't be read no
  longer causes a second copy. **Backups:** Restore asks first, Import/Restore report
  their real result, **Undo** puts back exactly what was there (`ws-settings undo`),
  named cards are kept aside before a reset, and the file chooser no longer blocks the
  write queue. **Setup tab** for Hyprland integration, Backup and the log. Fixes: the
  editor reloads when pointed at another card while open (it could save one card's
  label onto another); deleting a room or profile takes two presses; a profile's
  confirm row can't move to another profile; cards closed for a profile keep their
  label until their apps are gone; status answers are matched by content, not line
  number; **+** with ten cards says so; a window drop is confirmed only for a real
  window; a room's placeholder name ("Workspace 3") isn't put on the card it opens on.
- **1.20.1**: Every animation now follows the Omarchy plugin motion rules: durations go
  through `Style.duration`, so **`omarchy toggle animations`** turns them all off;
  ease-out curves only (no overshoot or ease-in); nothing grows from far below its size
  (the lifted card and the drop confirmation start at 0.96–0.97); exits are shorter than
  entrances and everything stays under 300 ms. A test enforces it.
- **1.20.0**: **Arrange the stack by hand:** in the fanned-out stack (and the one-container
  list) press a card and drag it up or down; the other cards step aside and the order is
  saved on release, the same `order` the bar uses. Click still goes there, right-click
  still edits. Review fixes from the marketplace: the **Window drop** switch never runs
  the installer (new `ws-setup drop on|off` changes only the generated file of an
  installed integration; before that the switch just picks what **Install** sets up).
  Room and profile saves check that the apps were read (`ws-room capture` and
  `capture-deck` now fail when Hyprland's window list can't be read, and `capture-deck`
  is all or nothing), so a failed read never replaces a saved room or profile with an
  empty one; the profile button says **Update** when the name is taken. **Move & delete**
  keeps the card until its windows have really moved (new editor states for moving and
  a failed move, with **Try again**). Reopening a profile onto cards already on the bar
  reads what's open there first and compares folders for terminals and file managers.
- **1.19.1**: When every card is in the stack chip and the active workspace has no name
  or emoji, the chip now reads **Workspace N** instead of a bare number, so it no longer
  looks like "9 9" next to the card count.
- **1.19.0**: **Overflow stack.** When the cards don't all fit, the ones that fit stay on
  the bar and the rest go into a stack chip before **+**; click it to fan them out (click
  a card to go there, right-click to edit it, **↑** moves it to the front of the bar, drag
  a card onto the chip to stack it). The chip takes the active card's colour and emoji
  while that workspace is inside. **One container:** new **Stack every card once there are
  more than** (Off, 1–6) puts all the cards into the chip, which then shows the active
  workspace's name. **Stable under the pointer:** the bar reveals hidden indicators on
  hover, which used to make the cards re-fit (and cover the indicators for a moment) every
  time the pointer crossed the bar; the widget now always leaves that room free and
  re-measures every 0.4 s instead of every 2 s. **Stack cards that don't fit** (Settings →
  Appearance) switches back to the compact chips of 1.18. New settings `overflow`,
  `stackAfter`; internal `fitReserve`.
- **1.18.0**: The cards never cover the rest of the bar: with many cards they shorten their
  names, then shrink to compact chips (emoji, icon or number), so the clock and the centre
  of the bar stay visible. New **Close…** in the card editor closes a workspace's apps but
  keeps its card (name, emoji, colour, place) on the bar. New setting `kept`.
- **1.17.0**: Icons and emoji no longer overlap neighbouring cards. An emoji is drawn in a
  fixed box and shrinks to fit it, so wide colour-emoji glyphs and multi-part emoji (🧑‍💻,
  flags, skin tones) stay inside their card, and card widths account for the emoji's real
  width. Cards have a little more room between them (`Style.space(3)` instead of `1`), so
  borders, the focus corners and the glide/slide animations never paint over a neighbour.
  New **Add icon from file…** button in the card editor's Your icons tab: pick an image
  and the editor returns with it set, since a file can't be dragged onto the editor (it
  closes on any click outside it). The icon buttons wrap onto a second line when needed.

- **1.16.3**: Security fix from the marketplace review: window titles in the hover preview
  (and every other text in the widget) are shown as plain text. Qt's default would read a
  title containing an HTML `<img>` tag as rich text and fetch the image from its web
  address when the preview opened. A test checks every text item.

- **1.16.2**: Only the active profile is marked **● Active** and locked. Before, any profile
  whose cards were all on the bar (for example after saving a smaller profile from the same
  bar) was also marked Active and locked, so you couldn't switch back to it. Switching
  reuses those cards, so nothing is duplicated.

- **1.16.1**: `python3` is listed as a requirement (it carries room commands to Hyprland's
  socket). Without it, rooms still open through `hyprctl`, with a note in the log that
  their commands are then visible in `ps`.

- **1.16.0**: **Privacy fixes** from the marketplace review: room data (folders, titles,
  commands) no longer appears in process arguments. Settings are written inside the shell,
  rooms reach `ws-room` on stdin, `ws-room` uses Hyprland's socket, and `ws-settings
  import` writes `shell.json` itself. Backups, exports and logs are private (`700`/`600`),
  existing ones are fixed. New [Privacy](#privacy) section.
  **Profiles**: save a whole deck of cards (names, emoji/icons, colours, apps,
  order) as one profile and reopen exactly that bar in one click, closing or keeping the
  other cards' apps. One profile is active at a time and can't be opened twice (locked while
  on the bar or starting; Restore brings back deleted cards; identical copies are refused). New Profiles tab. `ws-room capture-deck` / `launch-deck`; launching
  several rooms at once shares one window watcher, so two rooms with the same app (e.g. two
  terminals) don't take each other's windows. Profiles are part of backups and export.

- **1.15.0**: Hardening and update-proofing, from an external review.
  - Rooms store argument lists, not shell strings; every argument is quoted at launch,
    programs must exist, flatpak ids are allowlisted; old rooms are converted without
    running anything. `ws-room check` shows what a room would start.
  - One Lua escaper for everything sent to Hyprland; stored labels, rooms and recent lists
    are bounded; all `shell.json` writes go through one queue.
  - **Hyprland integration** managed by `ws-setup` (install / remove / status / reapply) as
    one generated file and one marked block, with backups and automatic rollback on
    config errors; Settings shows its state and offers **Re-apply** after updates;
    optional post-update hook. Window drop only reacts to real window drags.
  - **Backup and restore** of all settings (automatic after each change), export/import,
    and a notice when an update seems to have wiped them.
  - Failures are logged to `~/.local/state/hud-workspaces/log` instead of hidden; the widget
    fails soft if the bar's internals change; warns on an untested Hyprland version.
  - Rooms reopen Electron apps (e.g. Signal) correctly.

- **1.14.0**: Rooms reopen Files (Nautilus) windows at the folder they showed, and find a
  terminal's folder even when a program has changed its title. Window drop no longer moves a window when you drag a tab, text or a file
  inside it up to the bar (1.15 moves this into [Hyprland integration](#hyprland-integration)).
  [Custom icons](#custom-icons): use your own SVG/PNG images instead of an
  emoji on cards and rooms, with optional tinting. An **Icon library** window to drag
  image files into (or add them with the file chooser); the icon list updates live.

- **1.13.0**: Card editor: emoji category tabs and a **Recently used** tab, paste any emoji
  (skin tones, newest emoji), 16 swatches, a full colour picker (saturation/brightness,
  hue, hex) and recent custom colours.
- **1.12.3**: Rooms keep a GNOME Terminal's folder even when several terminal windows are
  open (read from the window title).
- **1.12.2**: Author credit is now Nasser Al-Ostath (About tab, manifest, LICENSE, README).
- **1.12.1**: The 200bps.ai logo heads the **About** tab (light or dark version to match
  the theme; click it to open the site).
- **1.12.0**: Saved rooms (card editor → **Save as room**, open from the new **Rooms** tab).
  Super+number follows the bar order (`ws-step slot|move|move-silent`, setting
  **Keys follow the bar**). The right-click **+** panel gets **Rooms**, **How to use** and
  **About** tabs. Fix: switching off **Natural swipe** (or any on/off setting read by
  `ws-step`) was ignored. MIT `LICENSE` added.
- **1.11.0**: **Close apps & delete** finishes on its own: the card is removed once the
  last app closes, even if the editor was dismissed (e.g. by a save dialog) — no
  second delete needed.
- **1.10.0**: Bold active card: the current workspace's card is filled solid with its
  colour and contrasting text (toggle under Appearance).
- **1.9.0**: Fresh start after reboot: cards return to 1–5 with no names, emoji,
  colours, custom order or deletions (toggle in the transition panel; transitions kept).
- **1.8.0**: Delete a workspace from the card editor: empty ones go straight away; for
  ones with windows, move each window to another card or a new workspace, or close the
  apps (with confirmation). Right-click a card to open the editor.
- **1.7.0**: Six transitions (Glide, Slide, Rise, Lift, Crossfade, Instant), six motion
  curves, duration slider (ms) and slide-distance slider; swipe direction and
  wrap-around toggles in the panel; this guide. Fixes the 1.6 speed presets, which were
  inverted (your previous choice is kept as the duration it actually ran at).
- **1.6.1**: Scroll wraps around; swipe direction reversed.
- **1.6.0**: Transition picker (right-click +); slides follow the bar direction.
- **1.5.0**: 3-finger swipe follows the bar order (`ws-step`).
- **1.4.0**: Card editor you can type in; full emoji picker; colour emoji on cards.
- **1.3.0**: Names shown on cards (cards widen to fit).
- **1.2.0**: Name / emoji / colour per workspace; drag-reorder overlap fixed.
- **1.1.1**: Stable baseline: plugin id fixed, rename repaired.
