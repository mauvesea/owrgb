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

During overworld NPC, sign, and scripted map dialogue, the first 54 font
tiles (`$80`–`$b5`) are cleared. One glyph is written into the left four
pixels of an allocated tile;
the next glyph is written into its right four pixels. Each letter keeps its
usual printing delay. The two text rows use these tiles, with the remaining
tiles available while text scrolls. A popup over dialogue draws its regular
full-width letters into available tiles, then returns to half-width dialogue.
Portrait tiles are separate. Battles and other screens use the regular font;
font loading restores it when the dialogue window is dismissed.
