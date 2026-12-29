# QuickNote MD

A tiny, always-there Markdown scratchpad for Mello-Workspace. One hotkey, one file on disk, zero ceremony — for the kind of note you want to jot down *right now* and glance back at later.

![QuickNote MD — Edit mode next to View mode](docs/screenshot.svg)

> The screenshot above is a hand-drawn mockup (not a live capture) built from this plugin's actual colors/fonts — it accurately reflects the current look, but pixel-check it against the running app if you need exact detail.

## Why it exists

Most "quick note" tools are either a browser tab you'll lose in five minutes, or a full app that's overkill for "remember to ping Sam." QuickNote MD is neither: it's a borderless, always-on-top window that hides instead of closing, so your note is exactly where you left it every time you summon it.

## Using it

| Key | Does |
|---|---|
| `Win + Ctrl + M` / `Win + Alt + M` | Show/hide the window (brings it to focus when showing) |
| `Alt + V` | Toggle between **Edit** and **View** mode |
| `Esc` / Click `X` | Hide window (your note is never destroyed, just hidden) |
| `Ctrl + MouseWheel`, `Ctrl` `+` / `-` | Adjust editor & preview font zoom size |
| `Ctrl+0` | Reset zoom to 100% |
| `Ctrl+B` / `Ctrl+I` | Bold / italic the selection *(Edit mode only)* |
| `Ctrl+Shift+C` | Wrap selection in `code` *(Edit mode only)* |
| `Ctrl+V` | Paste an image from the clipboard — embedded inline, not saved to a file |

### Edit mode vs. View mode

QuickNote MD doesn't use a split-pane editor+preview — it's one mode at a time:

- **Edit mode** — a plain, editable Markdown textarea. This is where you write.
- **View mode** — your note rendered as formatted Markdown, and **read-only**. If you try to type while in View mode, nothing changes — the status bar flashes *"Read-only in Preview mode — press Alt+V to toggle Edit mode"* instead of silently eating your keystrokes.

`Alt + V` is the hotkey to switch between them, in either direction.

### Where your note lives

Everything is stored under `%AppData%\Mello-Workspace\QuickNoteMD\`:

- `note.md` — your note, plain UTF-8 Markdown, autosaved ~600ms after you stop typing
- `window.ini` — last window position/size and theme mode, restored on next show
- `webview2-data\` — the embedded browser's own profile data (cache, etc.)

There's exactly one note. It's a scratchpad, not a notebook.

## What it can and can't render

Rendering is via [marked](https://marked.js.org/) with GitHub-flavored Markdown (tables, task lists `- [ ]`/`- [x]`, strikethrough) and line breaks preserved.

- **No syntax highlighting** — fenced code blocks (` ```powershell `) render as plain monospace text on a flat background, no per-token coloring.
- **No auto-prettify/reformatting** — the content of a code block (or anything else) is rendered exactly as typed; nothing gets reformatted (e.g. a minified JSON blob stays minified).
- **No raw HTML** — any literal `<tag>` you type is stripped, not rendered. This is intentional: QuickNote MD is a local single-user scratchpad, not a sanitized document viewer, so raw HTML is dropped rather than risk executing something unexpected.
- Pasted images are embedded inline as base64 `data:` URIs directly in the Markdown — no separate image files, no broken relative links if the note (or the whole install) moves.

## Theming

The window follows the Windows light/dark setting automatically (`AppsUseLightTheme`) by default, and updates live if changed in Windows Settings. In the Mello-Workspace tray menu, choose **Plugins → QuickNote MD → Theme Mode → Auto (Follow Windows), Light, or Dark**. The selected mode is marked and changes apply immediately. Standalone QuickNote MD exposes the same choices directly under **Theme Mode**. Your choice persists in `window.ini`.

## Blurred background

On Windows 11 22H2 or later, QuickNote MD uses native Desktop Acrylic to blur the desktop behind the note. In *Settings > Plugins > QuickNote MD* you can instead choose Mica (a faint wallpaper tint) or Normal (solid, lowest GPU use). For Acrylic you can set the tint colour and transparency, separately for light and dark themes; Windows fixes the blur strength. Mica follows your desktop wallpaper. Dark mode adds a fixed `#170a22` tint; light mode uses a pale tint. Text and images remain fully opaque.

The window no longer fades on focus loss, and the old opacity shortcuts and saved opacity value are no longer used. QuickNote MD switches to its solid theme background when Battery Saver or Energy Saver is active, transparency effects are disabled, or high contrast is enabled. Dark mode restores the original solid `#170a22`; light mode uses its solid light surfaces. Acrylic returns automatically when those conditions clear. Losing focus changes nothing: the window keeps its backdrop, and its title bar keeps the focused look. Systems without Acrylic support also use the solid theme background.

## Architecture note

This plugin is `#Include`d directly into `Mello-Workspace.ahk` rather than run standalone. Its own folder (`vendor/`, `assets/`) is resolved via `A_LineFile` at load time, *not* `A_ScriptDir` — `A_ScriptDir` always points at the main script's directory, which breaks relative paths for anything `#Include`d from elsewhere. See `QNMD_SELF_DIR` at the top of `QuickNoteMD.ahk` if you're touching path handling here.
