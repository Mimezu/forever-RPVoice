# Clean Forever look

Look key `clean`, label "Clean Forever": BindCards' smooth, warm, dark theme
(BindCards `docs/CLEAN-SKIN.md`) for the /rpv window. Picked in /rpv, Keys and
look; saved account-wide in `RPVoiceDB.theme` (`legacy` by default).

## Tokens (same values as BindCards)

| Token | Value | Use |
|---|---|---|
| window top / bottom | `#261910` → `#17100A` | window gradient |
| panel | `#1C130C` | cards |
| well | `#0F0A06` → `#150E09` | edit boxes, segmented and stepper wells |
| line | `#4A3620` | card rims, well rims, rules |
| border | `#5A4326` | control rims |
| line strong | `#7A5C2E` | window rim |
| gold | `#F2CC6B` | selection, focus, primary rim, tick |
| raised | `#2A1D11` | buttons, unset keycap |
| cap | `#F6E9C8` → `#D6BD8A`, edge `#7A5F33` | bound keycap (parchment) |
| title | `#FFF3D6` | window and card headings |
| text | `#F0E2C4` | body, checks, cells |
| muted | `#B8A584` | row labels, notes |
| faint | `#8F7D60` | hints, disabled |
| gold ink | `#FFE7A6` | selected cell, primary button |
| cap ink | `#2A1A0C` | text on a bound keycap |

## Parts

| Part | Clean Forever |
|---|---|
| Window | gradient plate inside the frame (inset 6, 8, 4, 3), rim, soft drop shadow; own close (the cross alone, a raised plate and gold cross under the mouse; the Legacy close is hidden) |
| Card | panel fill, thin line rim, title-ink heading |
| Segmented, stepper | an inset well; the picked cell is bronze with a gold rim and soft glow; hover rim |
| Edit box | dark well; gold rim and glow while typing |
| Check | small dark tile; gold rim and tick when on |
| Keycap | parchment cap when bound, dark when unset, bronze and gold while it listens |
| Button | raised bronze, hover rim, sinks when pressed. Close is primary: bronze with a gold rim and gold ink, never a gold fill |

The game's Settings page (AddOns, RP Voice) and the minimap icon keep their own look.

## Files

- `CleanSkin.lua`: roles, painting, give-back. On only while the look is Clean Forever;
  switching to Legacy hides every Clean piece and puts each Legacy texture, frame,
  backdrop and text colour back as it was.
- `Assets\Clean\*.png`: 9-slice art, made with PIL by `tools\clean_art.py`
  (`--preview X.png` also draws a mock /rpv window). Pieces shared with BindCards
  are pixel-identical to its `Assets\Clean\Skin`; `cap` and `check` are RP Voice's own.
- Every slice is pinned by two anchors to the frame's edges, never placed by size
  (no seams at odd UI scales, BindCards 0.6.3).
- `tests\test_clean.lua`: headless check of all of this.
- New or changed PNGs need a game restart; /reload does not load new textures.
