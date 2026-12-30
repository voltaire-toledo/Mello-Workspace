#!/usr/bin/env python3
"""Build a source-linked shortcut and settings reference for GitHub Pages."""
from html import escape
from pathlib import Path
import re
import sys
import os

ROOT = Path(__file__).resolve().parent.parent
OUTPUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / 'pages' / 'reference.html'
SOURCE = 'https://github.com/voltaire-toledo/Mello-Workspace/blob/' + os.environ.get('GITHUB_SHA', 'main') + '/'


def source_files():
    for directory in ('lib', 'plugins'):
        for path in sorted((ROOT / directory).rglob('*.ahk')):
            if 'vendor' not in (part.lower() for part in path.parts):
                yield path


def line_link(path, n):
    rel = path.relative_to(ROOT).as_posix()
    return f'<a href="{SOURCE}{escape(rel)}#L{n}">{escape(rel)}:{n}</a>'


def table(headers, rows):
    header = ''.join(f'<th scope="col">{escape(x)}</th>' for x in headers)
    body = ''.join('<tr>' + ''.join(f'<td>{cell}</td>' for cell in row) + '</tr>' for row in rows)
    return f'<table><thead><tr>{header}</tr></thead><tbody>{body}</tbody></table>'


def code(s):
    return '<code>' + escape(s) + '</code>'


registry = []
hotkeys = []
hotstrings = []
plugin_defaults = []
for path in source_files():
    context = 'Global'
    block_comment = False
    for number, line in enumerate(path.read_text(encoding='utf-8-sig').splitlines(), 1):
        text = line.strip()
        if text.startswith('/*'):
            block_comment = True
        if block_comment:
            if '*/' in text:
                block_comment = False
            continue
        if not text or text.startswith(';'):
            continue
        if text.lower().startswith('#hotif'):
            context = text[6:].strip() or 'Global'
            continue
        # Plugin defaults are registered dynamically rather than declared as hotkeys.
        if path.name == 'QuickNoteMD.ahk':
            match = re.match(r'global QNMD_HotkeyToggle := "([^"]+)"', text)
            if match:
                plugin_defaults.append(('QuickNoteMD toggle', code(match.group(1)), line_link(path, number)))
        elif path.name == 'SoundSwap.ahk':
            match = re.match(r'cfg\["Hotkey(Input|Output)"\] := "([^"]+)"', text)
            if match:
                plugin_defaults.append(('SoundSwap cycle ' + match.group(1).lower(), code(match.group(2)), line_link(path, number)))
        # Registry declarations use quoted id, label, category, and default binding.
        match = re.match(r'ActionRegistryRegister\("([^"]+)",\s*"([^"]+)",\s*"([^"]+)",\s*"([^"]*)"', text)
        if match:
            identifier, label, category, binding = match.groups()
            registry.append((escape(label), escape(category), code(binding), code(identifier), "Fixed" if re.search(r"editable:\s*false", text) else "Editable", line_link(path, number)))
            continue
        # AHK literal hotstrings begin with :options: and include an unescaped :: delimiter.
        if text.startswith(':'):
            match = re.match(r'^:([^:]*):(.+?)(?<!`)::(.*)$', text)
            if match:
                options, trigger, action = match.groups()
                hotstrings.append((code(trigger), code(options or '(default)'), code(action.strip()), code(context), line_link(path, number)))
            continue
        # Literal hotkey definitions may occur within conditional or plugin contexts.
        if '::' in text and not text.startswith(('"', "'")):
            binding, action = text.split('::', 1)
            if binding and not re.search(r'[";{}()]', binding):
                hotkeys.append((code(binding.strip()), code(action.strip()), code(context), line_link(path, number)))

if not registry or not hotkeys or not hotstrings:
    raise SystemExit('Reference generation failed: an expected shortcut category is empty')

page = r'''<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Shortcut and settings reference | Mello-Workspace</title>
<style>body{font:16px/1.55 system-ui,sans-serif;max-width:1100px;margin:auto;padding:1.5rem;color:#202629}a{color:#165a72}table{border-collapse:collapse;width:100%;margin:1rem 0}td,th{border:1px solid #cad2d4;padding:.4rem;text-align:left;vertical-align:top}code{white-space:pre-wrap;overflow-wrap:anywhere}th{background:#eef3f3}nav a{margin-right:1em}.table-wrap{overflow:auto}</style></head><body>
<p><a href="index.html">Mello-Workspace</a></p><h1>Shortcut and settings reference</h1>
<nav><a href="#settings">Settings</a><a href="#actions">Configurable actions</a><a href="#hotkeys">Other hotkeys</a><a href="#hotstrings">Other hotstrings</a></nav>
<p>This reference is generated from the repository source. Bindings shown are defaults; personal settings can change them. AutoHotkey notation uses <code>^</code> for Ctrl, <code>!</code> for Alt, <code>#</code> for Win and <code>+</code> for Shift. Source links identify the commit used to build this page when published by GitHub Actions.</p>
<h2 id="settings">Settings</h2>
<p>Open Settings from the tray menu. General settings include launch at Windows sign-in, startup sound, Office key neutralization and the Win+C Copilot shortcut. Use Save to apply the general settings.</p>
<p>The Hotkeys and Hotstrings tabs show actions registered with the action catalog. You can record, disable or restore bindings for editable actions; fixed actions retain their defaults; changes apply while the application is running. Custom hotstrings can also be added and removed. Other source-defined bindings below are not necessarily editable in this dialog.</p>
<p>The Plugins tab has QuickNoteMD and SoundSwap settings. Window Management and Chords display their current feature information. System Info shows the settings path and offers a button to open its folder.</p>
<p>Most settings are stored in <code>%APPDATA%\Mello-Workspace\settings.json</code>; launch at startup uses the Windows Run registry key. Plugin-specific storage and legacy Windows registry values may also apply.</p>
<h2 id="actions">Configurable catalog actions</h2><p>These entries are registered in the action catalog, including catalog hotstrings.</p>
''' + '<div class="table-wrap">' + table(('Action', 'Category', 'Default', 'ID', 'Availability', 'Source'), registry) + '''</div>
<h2>Plugin hotkey defaults</h2><p>These are plugin runtime defaults; plugin configuration may override them.</p>
''' + '<div class="table-wrap">' + table(('Action', 'Default', 'Source'), plugin_defaults) + '''</div>
<h2 id="hotkeys">Other hotkeys</h2><p>Literal declarations found in application and plugin source. The condition is the nearest preceding <code>#HotIf</code> in the same file; plugin-specific runtime conditions may also apply. Source text is shown because an action can span multiple lines. Commented-out declarations are excluded.</p>
''' + '<div class="table-wrap">' + table(('Binding', 'First line of action', 'Condition', 'Source'), hotkeys) + '''</div>
<h2 id="hotstrings">Other hotstrings</h2><p>Literal declarations found in application and plugin source. AutoHotkey escape sequences and options are shown as written; source links show complete multiline actions. User-defined hotstrings are not included.</p>
''' + '<div class="table-wrap">' + table(('Trigger', 'Options', 'First line of action', 'Condition', 'Source'), hotstrings) + '''</div>
<p>Plugin shortcuts registered dynamically are documented in the <a href="https://github.com/voltaire-toledo/Mello-Workspace/tree/main/plugins">plugin documentation</a>.</p>
</body></html>'''
OUTPUT.parent.mkdir(parents=True, exist_ok=True)
OUTPUT.write_text(page, encoding='utf-8')
print(f'Generated {OUTPUT}: {len(registry)} catalog actions, {len(hotkeys)} hotkeys, {len(hotstrings)} hotstrings')
