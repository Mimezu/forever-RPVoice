# How RP Voice works

WoW addons cannot reach the network, so RP Voice has two parts.

- **The addon** knows who you are playing. When the helper asks, it puts a short tag in front of your chat line, for example `[[RPV race=Orc; faction=Horde; sex=male; chat=SAY]]`. It puts your line back as soon as the tag has been copied.
- **The helper** is WoW Helper (`C:\games\WowHelper`, its `docs/VOICE.md`; before 0.4.2 `helper\RPVoice.ahk`, AutoHotkey v2, kept here and still working the same way). It sends the tagged line to BridgeControl (`http://127.0.0.1:18080`) and pastes the answer back into the chat box. Its hotkeys only work while WoW is the active window.

## Shift+Enter, step by step

1. The helper presses Ctrl+Shift+F12. The addon adds the tag and selects the line.
2. The helper presses Ctrl+C.
3. The helper presses Ctrl+Shift+F11. The addon restores the line, selected.
4. The helper asks BridgeControl, then presses Ctrl+Shift+F11 again and pastes the answer.

You press Enter yourself, except for a talk with WoW Helper's Auto-send on.

## Hold Ctrl+Enter to talk

1. The helper records the microphone while you hold the keys (or a pad key set to Talk in Gamepad Companion).
2. On release, BridgeControl transcribes it (`/v1/audio/transcriptions`, about half a second; no language hint: French comes back as French).
3. The helper presses Ctrl+Shift+F10: the addon opens the chat box, or selects its text.
4. The transcript is pasted in. The helper presses Ctrl+Shift+F9 and the addon tags it as the Talk setting says:
   - Voice: as Shift+Enter (the voice, the channel switches, RP Voice on or off).
   - Normal with Language English: tagged `rp=off`, translated only, whatever RP Voice and the channel switches say.
   - Normal with Language Same (or Voice with RP Voice off, or the channel switched off): `talk=keep`, your words stay as heard.
   - Talk to (also a Gamepad Companion key or a Halo slice, MimezuChat.lua): `to=/p` (`/2` for Trade), and the helper types it before the line, so the chat box switches as if typed. Not in that channel: `send=no`, never sent for you.
5. Auto-send on (WoW Helper, Voice): the helper presses Enter.

WoW Helper, Voice, Toggle: press Ctrl+Enter (or Talk) once to start, once more to stop, not held. A talk not stopped ends after 60 s.

## Language English

- RP Voice on: the rewrite translates the line first, then gives it the voice.
- RP Voice off: the addon still tags the line, with `rp=off`; the helper only translates it into plain English. Off with Language Same: nothing happens.

## Rewrite rules

- Each line gets a word budget based on what you typed and the style. If an answer runs long, the helper asks once more and keeps the shorter one.
- No added sentences, battle cries or poetry.
- Your jokes stay jokes. `insert joke here` or `{a joke about X}` lets the character write that part.
- Language English: the line is translated into English, then rewritten.
- `/emote` lines become actions and `/yell` lines become shouts. Party and guild lines stay practical.

## Helper settings

The top of WoW Helper's `src/voice.rs` (and of `helper\RPVoice.ahk`) sets the hotkeys, the model (`gpt-6-luna`), fast mode, reasoning effort (`medium`), the BridgeControl addresses and the timeout. WoW Helper: Pad page, Voice: On, Toggle, Auto-send (`voice-settings.txt`: `voice on`, `talk toggle`, `send on`).
