# Half-width overworld dialogue

The overworld dialogue renderer reads `gfx/font/half_width.png`. The first
8×8 cell is blank; its 95 four-pixel glyphs follow in this order:

```text
!"#♂♀&'()×+,-./0123456789:;<=>?ÉABCDEFGHIJKLMNOPQRSTUVWXYZ[\]^_éabcdefghijklmnopqrstuvwxyz{¦}|‾
```

`constants/charmap.asm` maps characters already present in the normal font and
adds dialogue-only codes for the others. Use `<HASH>` for a literal `#`;
the existing `#` text token still expands to `POKé`. An ordinary space uses
one blank half cell. Characters absent from the image display as `?` in
dialogue. Bold text displays with the same half-width glyph as regular text.
The regular font's packed contractions (`'d`, `'l`, `'s`, `'t`, `'v`, `'r`,
and `'m`) print as two separate half-width characters in dialogue. They
remain single glyphs on screens using the regular font.
The packed `<...>`, `<PK>`, and `<MN>` glyphs likewise display as `...`,
`PK`, and `MN` in half-width dialogue.

During overworld NPC, sign, and scripted map dialogue, the first 36 font
tiles (`$80`–`$a3`) are cleared. One glyph is written into the left four
pixels of an allocated tile;
the next glyph is written into its right four pixels. Each letter keeps its
usual printing delay. Scrolling completes before the new line is printed,
so the two text rows reuse these tiles without a third reserved row.
A popup over dialogue draws its regular
full-width letters into available tiles, then returns to half-width dialogue.
Portrait tiles are separate. Battles and other screens use the regular font;
font loading restores it when the dialogue window is dismissed.

## Start Menu

The Start Menu uses the same four-pixel glyphs, packed consecutively starting
at `$a4`, immediately after the dialogue allocation. Each visible label uses
exactly `ceil(character count / 2)` tiles:

| Label | Tiles |
| --- | --- |
| POKéDEX | 4 |
| POKéMON | 4 |
| ITEM | 2 |
| Player name | 4 (fixed) |
| SAVE / link-mode RESET | 2 / 3 |
| OPTION | 3 |
| EXIT | 2 |

With a seven-character name, this totals 21 tiles with the Pokédex and SAVE,
or 22 with RESET. Omitting the Pokédex saves four more tiles. A shorter name
still reserves four tiles so the bag has a predictable allocation. The
border, menu cursor, spacing, and hit areas stay the same.

Menu tiles are composed as complete letter pairs in RAM, then replaced during
VBlank. The old letters remain visible until the replacement is ready; an
unchanged tile is not uploaded again. Tilemap transfer is paused while drawing
the menu so intermediate cleared backgrounds never reach the screen. Before
opening a submenu other than ITEM, its labels and the font are restored to their regular
forms before saving the background. Returning redraws the half-width labels.
Selecting EXIT, or closing with B or Start, skips this font restoration and
returns directly to the map's normal sprite graphics reload.
This keeps the bag, party, trainer card, options, and save screens on their
regular font. Portrait tiles still begin at `$c0` and do not overlap either
allocation.

## Overworld bag

ITEM keeps the half-width Start Menu graphics loaded while opening the side
menu. The four visible bag rows each own six tiles for an item name (up to
12 characters) and four tiles for the multiplication sign and quantity.
The same name slots also display CANCEL. Key items keep the quantity blank.

| Allocation | Tile IDs |
| --- | --- |
| First bag row | `$80`–`$89` |
| Second bag row | `$8a`–`$93` |
| Third bag row | `$94`–`$9d` |
| Reserved Start Menu area | `$a4`–`$b9` |
| Fourth bag row | `$ba`–`$c3` |
| USE | `$c4`–`$c5` |
| TOSS | `$c6`–`$c7` |
| Spare cached row: name | `$9e`–`$a3` |
| Spare cached row: quantity | `$c8`–`$cb` |
| Second spare cached row | `$cc`–`$d5` |

Four rows are visible, with two spare rows available for incoming entries and
SELECT stack redistribution. The renderer matches cached item/quantity pairs;
normal scrolling compiles only the incoming row into an 80-byte RAM buffer.
Its glyphs are uploaded to off-screen tiles in a single VBlank. The list body
then switches all tile references together during another VBlank, preserving
the old list until every new entry is ready. The unchanged header is installed
once on entry. The VBlank handler gives these transfers the VRAM budget for
that frame, retaining the previous sprite OAM and animated background tiles
while still processing audio, timekeeping and joypad polling. The original
extra redraw/input delays are skipped for this bag. Reordering cached entries
requires no glyph uploads. Start Menu graphics remain loaded throughout.

The USE/TOSS popup also uses half-width glyphs. Bag graphics may
overlap portrait tiles because the bag and dialogue are mutually exclusive.
After choosing USE or TOSS, the bag closes onto the saved half-width Start Menu
without restoring regular-font labels. Item messages use dialogue tiles, while
the numeric quantity picker uses unaffected digit/multiplication glyphs. A
party, Pokédex or Town Map screen restores the regular font after fading out. Re-entering the bag
rebuilds its half-width cache. Battle bags, shops and PC
item lists retain their existing rendering.

Run `python3 tools/test_half_width_bag.py` after building `owrgb.sgb` for
headless PyBoy checks of visible-row preservation, VBlank timing, scrolling
latency, cached reorder/quantity updates, and item-screen transitions. The
test runs against a temporary ROM copy and does not write the game's save.
