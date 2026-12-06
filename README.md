# RP Voice

Rewrites your chat line, typed or spoken, in your character's roleplay voice, using BridgeControl.

## Install

1. Put the `RPVoice` folder in `_forever_\Interface\AddOns\`.
2. Run WoW Helper (Pad page, Voice: On).
3. Run BridgeControl.

## Use

1. In WoW Forever, type a line in chat and press Shift+Enter.
2. Or hold Ctrl+Enter, talk, release. On a pad: Gamepad Companion, Choose › Gamepad › Talk.
3. Check the new line, then press Enter.

- Talk: Voice or Normal (/rpv, Voice). Normal: your words as said; translated with English.
- Talk to: Say, Party, Raid, Guild, General, Trade, Yell, Emote, Reply. Also on pad keys (Gamepad Companion, Chat) and Halo slices (Chat).
- Auto-send (/rpv, Voice): talk lines sent for you, no Enter.
- WoW Helper, Voice: Toggle (press, talk, press again), Auto-send (talk lines sent for you).
- Typed lines are never sent for you.
- `{a joke about gnomes}` or `insert joke here` lets the character write that part.
- Language: English translates any line first (/rpv, Voice). Off + English: translation only.
- Leave Ctrl+Shift+F9, F10, F11 and F12 unbound in WoW.
- Window key and minimap icon: /rpv, Keys and look.
- Look: Legacy or Clean Forever (/rpv, Keys and look). New art needs a game restart, not /reload.
- `helper\RPVoice.ahk` is the old AutoHotkey helper: WoW Helper replaces it. Run one, not both.

| Command | |
|---|---|
| `/rpv` | Settings |
| `/rpv on`, `/rpv off` | On or off |
| `/rpv test` | Show the tag |
| `/rpv help` | Status |

## Data

Settings are saved per character, in `WTF\Account\<account>\<realm>\<character>\SavedVariables\RPVoice.lua`; the minimap icon and the look account-wide.

## Test

```
lua5.1 tests\test_tag.lua
lua5.1 tests\test_keys.lua
lua5.1 tests\test_clean.lua
lua5.1 tests\test_owner.lua
WowHelper.exe --voice-test "[[RPV race=Dwarf; faction=Alliance; sex=male; chat=SAY]] good morning"
WowHelper.exe --voice-stt talk.wav
```

## Changes

- 0.8.1: the per-character save carries its owner; a save copied from another character drops their name, persona and race.
- 0.8.0: Clean Forever look for the /rpv window (BindCards' smooth warm theme), picked in Keys and look.
- 0.7.1: open key bound after a /reload in combat; pad UI Settings > Open fix; minimap icon follows a resized minimap.

## More

[How it works](docs/how-it-works.md) · [Clean Forever](docs/CLEAN-SKIN.md)
