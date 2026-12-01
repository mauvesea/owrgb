; The dialogue font lives in ROM; each active tile holds two four-pixel glyphs.
; A blank tile is allocated for the first character, then its right half is
; filled by the second character. Non-dialogue text keeps the normal font.
InitDynamicDialogue::
    ld a, [wIsInBattle]
    and a
    ret nz
    ldh a, [hTextID]
    and a
    ret z ; start menu
.init
    ld a, [wDynamicDialogue]
    and a
    ret nz
    xor a
    ld [wDialogueSavedScreens], a
    ld [wDialogueHalfCursor], a
    ld hl, wDialogueGlyphs
    ld bc, 2 * DIALOGUE_TILE_COUNT
    call FillMemory
    ; Wipe all 36 VRAM tiles before drawing the first dialogue letter.
    ld hl, vFont
    ld bc, DIALOGUE_TILE_COUNT * TILE_SIZE
.clear
    xor a
    call WriteDialogueVRAM
    dec bc
    ld a, b
    or c
    jr nz, .clear
    ld a, 1
    ld [wDynamicDialogue], a
    ret

; Scripted PrintText calls outside DisplayTextID also draw map dialogue.
; Movie and battle screens have sprite updates disabled or no map text table.
InitOverworldPrintText::
    ld a, [wIsInBattle]
    and a
    ret nz
    ld a, [wUpdateSpritesEnabled]
    and a
    ret z
    ld a, [wCurMapTextPtr]
    ld b, a
    ld a, [wCurMapTextPtr + 1]
    or b
    ret z
    jp InitDynamicDialogue.init

; Return carry for a tilemap destination inside either dialogue text row.
; DE is preserved. The border, portraits and all menus stay on the static font.
IsDialogueTextCell::
    ld a, [wDynamicDialogue]
    and a
    ret z
    ld a, [wDialogueSavedScreens]
    bit 2, a ; the two-option popup uses the full-width font
    ret nz
    ld a, d
    cp HIGH(wTileMap + 14 * SCREEN_WIDTH + 1)
    jr nz, .bottom
    ld a, e
    sub LOW(wTileMap + 14 * SCREEN_WIDTH + 1)
    cp 18
    jr c, .yes
.bottom
    ld a, d
    cp HIGH(wTileMap + 16 * SCREEN_WIDTH + 1)
    ret nz
    ld a, e
    sub LOW(wTileMap + 16 * SCREEN_WIDTH + 1)
    cp 18
    ret nc
.yes
    scf
    ret

; C = source character ID, DE = tilemap cell. Called via PutTextGlyph.
PutDialogueGlyph::
    call IsDialogueTextCell
    jr c, .dialogue
    ; Some callers build strings in RAM; translate only tilemap writes.
    ld a, d
    cp HIGH(wTileMap)
    jr c, .static
    jr nz, .checkEnd
    ld a, e
    cp LOW(wTileMap)
    jr c, .static
.checkEnd
    ld a, d
    cp HIGH(wTileMap + SCREEN_AREA)
    jr c, .tilemap
    jr nz, .static
    ld a, e
    cp LOW(wTileMap + SCREEN_AREA)
    jr nc, .static
.tilemap
    ld a, c
    cp DIALOGUE_TILE_FIRST
    jr c, .static
    cp DIALOGUE_TILE_END
    jp c, PutDialogueFullGlyph
.static
    ld a, c
    ld [de], a
    ret
.dialogue
    ld a, [wDialogueHalfCursor]
    and a
    jr nz, .right
    ; Reuse a slot only after its previous tilemap references have gone away.
    push de
    ld b, DIALOGUE_TILE_FIRST
.find
    push bc
    ld a, b
    sub DIALOGUE_TILE_FIRST
    ld l, a
    ld h, 0
    ld bc, wDialogueGlyphModes
    add hl, bc
    ld a, [hl]
    pop bc
    and a
    jr nz, .occupied
    push bc
    ld a, b
    call DialogueTileReferenced
    pop bc
    jr nc, .free
.occupied
    inc b
    ld a, b
    cp DIALOGUE_TILE_END
    jr nz, .find
    pop de
    ld a, ' '
    ld [de], a
    ret
.free
    pop de
    ld a, b
    ld [de], a
    push bc
    push de
    ld a, b
    sub DIALOGUE_TILE_FIRST
    ld l, a
    ld h, 0
    ld de, wDialogueGlyphs
    add hl, de
    ld [hl], c
    ; Clear a reused tile as well as the initial blanking above.
    ld a, b
    call DialogueVRAMAddress
    ld bc, TILE_SIZE
.clearTile
    xor a
    call WriteDialogueVRAM
    dec bc
    ld a, b
    or c
    jr nz, .clearTile
    pop de
    pop bc
    jr DrawHalfWidthGlyph
.right
    ld a, [de]
    ld b, a
    cp DIALOGUE_TILE_FIRST
    jr c, .reset
    cp DIALOGUE_TILE_END
    jr c, DrawHalfWidthGlyph
.reset
    xor a
    ld [wDialogueHalfCursor], a
    jp PutDialogueGlyph
; C = source glyph, B = destination tile. Also used by the Start Menu.
DrawHalfWidthGlyph::
    ; Table entries are offsets in eight-byte tiles. $ff is an empty space.
    ld a, c
    ld l, a
    ld h, 0
    push bc
    ld bc, HalfWidthGlyphMap
    add hl, bc
    ld a, [hl]
    pop bc
    cp $ff
    jr z, .advance
    push de
    push bc
    push af
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    ld de, HalfWidthFontGraphics
    add hl, de
    ld de, wDialogueGlyphData
    ld bc, TILE_1BPP_SIZE
    ld a, BANK(HalfWidthFontGraphics)
    call FarCopyData2
    pop af
    pop bc
    pop de
    ld a, b
    call DialogueVRAMAddress
    ld de, wDialogueGlyphData
    ld b, TILE_1BPP_SIZE
    ld a, [wDialogueHalfCursor]
    and a
    jr nz, .rightRows
.leftRows
    ld a, [de]
    inc de
    push af
    call WriteDialogueVRAM
    pop af
    call WriteDialogueVRAM
    dec b
    jr nz, .leftRows
    jr .advance
.rightRows
    ; Source glyphs occupy the upper nibble; move them into the lower.
    ld a, [de]
    inc de
    swap a
    push af
    call OrDialogueVRAM
    pop af
    call OrDialogueVRAM
    dec b
    jr nz, .rightRows
.advance
    ld a, [wDialogueHalfCursor]
    xor 1
    ld [wDialogueHalfCursor], a
    ret

; Full-width text in menus or other screen regions shares the 36-tile pool.
; Reuse identical static glyphs and reserve their tiles until dialogue closes.
PutDialogueFullGlyph:
    push de
    ld hl, wDialogueGlyphs
    ld b, DIALOGUE_TILE_FIRST
.lookup
    ld a, [hli]
    cp c
    jr nz, .next
    push hl
    ld a, b
    sub DIALOGUE_TILE_FIRST
    ld l, a
    ld h, 0
    ld de, wDialogueGlyphModes
    add hl, de
    ld a, [hl]
    pop hl
    and a
    jr nz, .place
.next
    inc b
    ld a, b
    cp DIALOGUE_TILE_END
    jr nz, .lookup
    ld b, DIALOGUE_TILE_FIRST
.find
    push bc
    ld a, b
    sub DIALOGUE_TILE_FIRST
    ld l, a
    ld h, 0
    ld de, wDialogueGlyphModes
    add hl, de
    ld a, [hl]
    pop bc
    and a
    jr nz, .occupied
    push bc
    ld a, b
    call DialogueTileReferenced
    pop bc
    jr nc, .free
.occupied
    inc b
    ld a, b
    cp DIALOGUE_TILE_END
    jr nz, .find
    pop de
    ld a, '?'
    ld [de], a
    ret
.free
    ld a, b
    sub DIALOGUE_TILE_FIRST
    ld l, a
    ld h, 0
    push bc
    ld de, wDialogueGlyphs
    add hl, de
    ld [hl], c
    ld de, wDialogueGlyphModes - wDialogueGlyphs
    add hl, de
    ld [hl], 1
    pop bc
    push bc
    ld a, c
    sub DIALOGUE_TILE_FIRST
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    ld de, FontGraphics
    add hl, de
    ld de, wDialogueGlyphData
    ld bc, TILE_1BPP_SIZE
    ld a, BANK(FontGraphics)
    call FarCopyData2
    pop bc
    push bc
    ld a, b
    call DialogueVRAMAddress
    ld de, wDialogueGlyphData
    ld b, TILE_1BPP_SIZE
.row
    ld a, [de]
    inc de
    push af
    call WriteDialogueVRAM
    pop af
    call WriteDialogueVRAM
    dec b
    jr nz, .row
    pop bc
.place
    pop de
    ld a, b
    ld [de], a
    ret

; A = tile ID. HL = corresponding VRAM address, $80 maps to vFont.
DialogueVRAMAddress:
    sub DIALOGUE_TILE_FIRST
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld bc, vFont
    add hl, bc
    ret

; Menu glyphs are assembled off-screen. The left character initializes an
; eight-byte 1bpp tile; the right character completes and publishes it.
; Odd-length strings explicitly call CommitMenuGlyph for their last tile.
DrawStartMenuGlyph::
    push bc
    ld l, c
    ld h, 0
    ld bc, HalfWidthGlyphMap
    add hl, bc
    ld a, [hl]
    cp $ff
    jr z, .space
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    ld de, HalfWidthFontGraphics
    add hl, de
    ld de, wDialogueGlyphData
    ld bc, TILE_1BPP_SIZE
    ld a, BANK(HalfWidthFontGraphics)
    call FarCopyData2
    jr .compose
.space
    xor a
    ld hl, wDialogueGlyphData
    ld bc, TILE_1BPP_SIZE
    call FillMemory
.compose
    pop bc
    ld hl, wMenuGlyphData
    ld de, wDialogueGlyphData
    ld a, [wDialogueHalfCursor]
    and a
    jr nz, .right
    ld a, TILE_1BPP_SIZE
.leftRow
    push af
    ld a, [de]
    inc de
    and $f0
    ld [hli], a
    pop af
    dec a
    jr nz, .leftRow
    jr .advance
.right
    ld a, TILE_1BPP_SIZE
.rightRow
    push af
    ld a, [de]
    inc de
    swap a
    and $0f
    or [hl]
    ld [hli], a
    pop af
    dec a
    jr nz, .rightRow
    call CommitMenuGlyph
.advance
    ld a, [wDialogueHalfCursor]
    xor 1
    ld [wDialogueHalfCursor], a
    ret

; Publish one complete tile in VBlank. In particular, never erase the old
; letters while the PPU is drawing them. Leave enough VBlank time to copy
; both bitplanes before returning; LCD-off callers can copy immediately.
CommitMenuGlyph::
    ld a, [wBagStaging]
    and a
    jp nz, StageBagMenuGlyphEntry
    push bc
    ld a, b
    call DialogueVRAMAddress
    ld de, wMenuGlyphData
    ; Repeated menu redraws often contain the same text. Leave matching
    ; tiles alone, rather than waiting for VBlank to upload them again.
    push hl
    ld b, TILE_1BPP_SIZE
.checkRow
    ld a, [de]
    ld c, a
    di
.readable
    ldh a, [rSTAT]
    and STAT_BUSY
    jr nz, .readable
    ld a, [hli]
    cp c
    jr nz, .changed
    ld a, [hli]
    cp c
    jr nz, .changed
    ei
    inc de
    dec b
    jr nz, .checkRow
    pop hl
    pop bc
    ret
.changed
    ei
    pop hl
    ld de, wMenuGlyphData
.wait
    di
    ldh a, [rLCDC]
    bit B_LCDC_ENABLE, a
    jr z, .copy
    ldh a, [rLY]
    cp 144
    jr c, .retry
    cp 152
    jr c, .copy
.retry
    ei
    jr .wait
.copy
    ld b, TILE_1BPP_SIZE
.row
    ld a, [de]
    inc de
    ld [hli], a
    ld [hli], a
    dec b
    jr nz, .row
    ei
    pop bc
    ret

; Write one byte only when VRAM is accessible. Preserve BC and DE.
WriteDialogueVRAM:
    push af
    di
.wait
    ldh a, [rSTAT]
    and STAT_BUSY
    jr nz, .wait
    pop af
    ld [hli], a
    ei
    ret

OrDialogueVRAM:
    push af
    di
.wait
    ldh a, [rSTAT]
    and STAT_BUSY
    jr nz, .wait
    pop af
    or [hl]
    ld [hli], a
    ei
    ret

; A = tile ID. Carry means it is still visible or held by a saved screen.
DialogueTileReferenced:
	ld d, a
	ld hl, wTileMap + 13 * SCREEN_WIDTH
	call .scan
	ret c
	ld a, [wDialogueSavedScreens]
	bit 0, a
	jr z, .buffer2
	ld hl, wTileMapBackup + 13 * SCREEN_WIDTH
	call .scan
	ret c
.buffer2
	ld a, [wDialogueSavedScreens]
	bit 1, a
	jr z, .popup
	ld hl, wTileMapBackup2 + 13 * SCREEN_WIDTH
	call .scan
	ret c
.popup
	ld a, [wDialogueSavedScreens]
	bit 2, a
	jr z, .free
	ld hl, wBuffer
	ld bc, 5 * 6
	jr .loop
.free
	and a
	ret
.scan
	ld bc, 4 * SCREEN_WIDTH
.loop
	ld a, [hli]
	cp d
	jr z, .used
	dec bc
	ld a, b
	or c
	jr nz, .loop
	ret ; carry clear
.used
	scf
	ret

EndDynamicDialogue::
    ld a, [wDynamicDialogue]
    and a
    ret z
    ld hl, wTileMap
    call DecodeDialogueScreen
    ld a, [wDialogueSavedScreens]
    bit 0, a
    jr z, .buffer2
    ld hl, wTileMapBackup
    call DecodeDialogueScreen
.buffer2
    ld a, [wDialogueSavedScreens]
    bit 1, a
    jr z, .popup
    ld hl, wTileMapBackup2
    call DecodeDialogueScreen
.popup
    ld a, [wDialogueSavedScreens]
    bit 2, a
    jr z, ResetDynamicDialogue
    ld hl, wBuffer
    ld bc, 5 * 6
    call DecodeDialogueTiles
ResetDynamicDialogue::
    xor a
    ld [wDynamicDialogue], a
    ld [wDialogueHalfCursor], a
    ld [wDialogueSavedScreens], a
    ret

DecodeDialogueScreen:
    ld bc, 13 * SCREEN_WIDTH
    add hl, bc
    ld bc, 4 * SCREEN_WIDTH
DecodeDialogueTiles:
.loop
    ld a, [hl]
    sub DIALOGUE_TILE_FIRST
    jr c, .next
    cp DIALOGUE_TILE_COUNT
    jr nc, .next
    ; One static tile cannot reproduce two characters; clear this dialogue
    ; cell before reloading the normal font for a menu or another scene.
    ld [hl], ' '
.next
    inc hl
    dec bc
    ld a, b
    or c
    jr nz, .loop
    ret

SaveDialogueScreen1::
	ld a, [wDynamicDialogue]
	and a
	ret z
	ld hl, wDialogueSavedScreens
	set 0, [hl]
	ret
SaveDialogueScreen2::
	ld a, [wDynamicDialogue]
	and a
	ret z
	ld hl, wDialogueSavedScreens
	set 1, [hl]
	ret
LoadDialogueScreen1::
	ld hl, wDialogueSavedScreens
	res 0, [hl]
	ret
LoadDialogueScreen2::
	ld hl, wDialogueSavedScreens
	res 1, [hl]
	ret

SaveDialoguePopup::
	ld a, [wDynamicDialogue]
	and a
	ret z
	ld hl, wDialogueSavedScreens
	set 2, [hl]
	ret
LoadDialoguePopup::
	ld hl, wDialogueSavedScreens
	res 2, [hl]
	ret
; Index into the 8x8 cells of half_width.png. Tile zero is blank; the
; 95 listed characters begin at tile one, in the order given by
; !"#♂♀&'()×+,-./0123456789:;<=>?ÉABCDEFGHIJKLMNOPQRSTUVWXYZ[\]^_
; éabcdefghijklmnopqrstuvwxyz{¦}|‾. $ff means a blank half cell.
HalfWidthGlyphMap:
    db $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f ; $00
    db $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f ; $10
    db $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f ; $20
    db $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f ; $30
    db $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f ; $40
    db $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f, $1f ; $50
    db $1f, $1f, $03, $02, $06, $0b, $1c, $1d, $1e, $20, $3c, $3e, $3f, $5b, $1f, $5c ; $60
    db $07, $07, $02, $02, $1f, $0e, $5d, $5e, $5f, $1f, $1f, $1f, $1f, $1f, $1f, $ff ; $70
    db $21, $22, $23, $24, $25, $26, $27, $28, $29, $2a, $2b, $2c, $2d, $2e, $2f, $30 ; $80
    db $31, $32, $33, $34, $35, $36, $37, $38, $39, $3a, $08, $09, $1a, $1b, $3b, $3d ; $90
    db $41, $42, $43, $44, $45, $46, $47, $48, $49, $4a, $4b, $4c, $4d, $4e, $4f, $50 ; $a0
    db $51, $52, $53, $54, $55, $56, $57, $58, $59, $5a, $40, $07, $07, $07, $07, $07 ; $b0
    db $21, $22, $23, $24, $25, $26, $27, $28, $29, $2a, $2b, $2c, $2d, $2e, $2f, $30 ; $c0
    db $31, $32, $33, $34, $35, $36, $37, $38, $39, $3a, $1f, $1f, $1f, $40, $53, $1f ; $d0
    db $07, $1f, $1f, $0d, $07, $07, $1f, $01, $0e, $1f, $1f, $1f, $1f, $1f, $1f, $04 ; $e0
    db $1f, $0a, $1f, $0f, $0c, $05, $10, $11, $12, $13, $14, $15, $16, $17, $18, $19 ; $f0

; Move one tile only after the right-hand character of a dialogue cell.
; All other callers and screen positions retain their original tile width.
AdvanceDialogueCursor::
	push af
	ld a, [wDynamicDialogue]
	and a
	jr z, .advance
	ld a, [wDialogueSavedScreens]
	bit 2, a
	jr nz, .advance
	ld a, h
	cp HIGH(wTileMap + 14 * SCREEN_WIDTH + 1)
	jr nz, .bottom
	ld a, l
	sub LOW(wTileMap + 14 * SCREEN_WIDTH + 1)
	cp 18
	jr c, .checkHalf
.bottom
	ld a, h
	cp HIGH(wTileMap + 16 * SCREEN_WIDTH + 1)
	jr nz, .advance
	ld a, l
	sub LOW(wTileMap + 16 * SCREEN_WIDTH + 1)
	cp 18
	jr nc, .advance
.checkHalf
	ld a, [wDialogueHalfCursor]
	and a
	jr nz, .done
.advance
	inc hl
.done
	pop af
	ret
