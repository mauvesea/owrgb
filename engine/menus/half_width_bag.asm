; Cache four visible rows plus two off-screen rows. Scrolling only renders
; the incoming item; two spare rows also cover SELECT quantity redistribution.
DrawHalfWidthBagEntries::
    ldh a, [hAutoBGTransferEnabled]
    push af
    xor a
    ldh [hAutoBGTransferEnabled], a
.restart
    xor a
    ld [wBagNextSlots], a
    ld [wHalfWidthBagRow], a
    ld [wBagCacheOverflow], a
    hlcoord 5, 3
    lb bc, 9, 14
    call ClearScreenArea
    ld a, [wListPointer]
    ld e, a
    ld a, [wListPointer + 1]
    ld d, a
    inc de
    ld a, [wListScrollOffset]
    add a
    add e
    ld e, a
    jr nc, .pointerReady
    inc d
.pointerReady
    hlcoord 6, 4
.row
    ld a, [de]
    ld [wBagRowItem], a
    ld [wNamedObjectIndex], a
    ld [wCurItem], a
    cp $ff
    ld a, 0
    jr z, .quantityReady
    inc de
    ld a, [de]
    dec de
.quantityReady
    ld [wBagRowQuantity], a
    push de
    push hl
    call FindBagCacheSlot
    ld a, 1
    jr nc, .cached
    xor a
.cached
    ld [wBagMapOnly], a
    xor 1
    ld [wBagStaging], a
    and a
    jr z, .bufferReady
    xor a
    ld hl, wBagRowData
    ld bc, BAG_ROW_TILES * TILE_1BPP_SIZE
    call FillMemory
.bufferReady
    pop hl
    pop de
    ld a, [wBagCacheOverflow]
    and a
    jp nz, .resetCache
    ld a, [wBagMapOnly]
    and a
    jp nz, .cachedRow
    ld a, [wBagRowItem]
    cp $ff
    jr z, .cancel
    push de
    push hl
    call GetItemName
    call BagRowTile
    ld b, a
    call PrintBagHalfWidthString
    call RememberBagNameLength
    pop hl
    pop de
    push hl
    call IsKeyItem
    ld a, [wIsKeyItem]
    and a
    jr nz, .quantityDone
    call BagSlotBit
    ld b, a
    ld a, [wBagCachedHasQuantity]
    or b
    ld [wBagCachedHasQuantity], a
    push de
    ld bc, SCREEN_WIDTH + 8
    add hl, bc
    call BagQuantityTile
    ld b, a
    ld a, [wBagRowQuantity]
    call PrintBagQuantity
    pop de
.quantityDone
    pop hl
    push hl
    push de
    call FinishBagRow
    pop de
    pop hl
.mapped
    ld a, [wHalfWidthBagRow]
    inc a
    ld b, a
    ld a, [wListScrollOffset]
    add b
    ld b, a
    ld a, [wMenuItemToSwap]
    and a
    jr z, .next
    cp b
    jr nz, .next
    dec hl
    ld [hl], '▷'
    inc hl
.next
    inc de
    inc de
    ld bc, 2 * SCREEN_WIDTH
    add hl, bc
    ld a, [wHalfWidthBagRow]
    inc a
    ld [wHalfWidthBagRow], a
    cp 4
    jp nz, .row
    ld bc, -8
    add hl, bc
    ld [hl], '▼'
    jr .finish
.cachedRow
    call MapCachedBagRow
    ld a, [wBagRowItem]
    cp $ff
    jr z, .finish
    jp .mapped
.cancel
    call BagRowTile
    ld b, a
    ld de, .cancelText
    call PrintBagHalfWidthString
    call RememberBagNameLength
    call FinishBagRow
.finish
    xor a
    ld [wBagMapOnly], a
    call PlaceMenuCursor
    call PublishBagWindow
    ld a, [wBagNextSlots]
    ld [wBagVisibleSlots], a
    pop af
    ldh [hAutoBGTransferEnabled], a
    ret
.resetCache
    ; Unexpected bulk inventory replacement: retire the old list before
    ; invalidating its tiles. Normal scrolling and SELECT never need this.
    call LoadScreenTilesFromBuffer2DisableBGTransfer
    call PublishBagWindow
    xor a
    ld [wBagVisibleSlots], a
    ld [wBagValidSlots], a
    ld [wBagStaging], a
    jp .restart
.cancelText
    db "CANCEL@"

BagRowTile:
    ld a, [wBagRenderSlot]
    ld c, a
    ld b, 0
    push hl
    ld hl, BagNameTiles
    add hl, bc
    ld a, [hl]
    pop hl
    ret
BagQuantityTile:
    ld a, [wBagRenderSlot]
    ld c, a
    ld b, 0
    push hl
    ld hl, BagQuantityTiles
    add hl, bc
    ld a, [hl]
    pop hl
    ret
BagNameTiles:
    db BAG_FIRST_TILE, BAG_FIRST_TILE + 10, BAG_FIRST_TILE + 20
    db BAG_LAST_ROW_TILE, BAG_SPARE_NAME_TILE, BAG_SECOND_SPARE_TILE
BagQuantityTiles:
    db BAG_FIRST_TILE + 6, BAG_FIRST_TILE + 16, BAG_FIRST_TILE + 26
    db BAG_LAST_ROW_TILE + 6, BAG_SPARE_QUANTITY_TILE, BAG_SECOND_SPARE_TILE + 6
BagSlotBit:
    ld a, [wBagRenderSlot]
    ld c, a
    inc c
    ld a, 1
.loop
    dec c
    ret z
    add a
    jr .loop

; Carry = new row to render. Existing entries can be mapped without writes.
FindBagCacheSlot:
    xor a
    ld [wBagRenderSlot], a
.lookup
    call BagSlotBit
    ld b, a
    ld a, [wBagValidSlots]
    and b
    jr z, .next
    ld a, [wBagRenderSlot]
    ld e, a
    ld d, 0
    ld hl, wBagCachedItems
    add hl, de
    ld a, [wBagRowItem]
    cp [hl]
    jr nz, .next
    ld hl, wBagCachedQuantities
    add hl, de
    ld a, [wBagRowQuantity]
    cp [hl]
    jr z, .hit
.next
    ld hl, wBagRenderSlot
    inc [hl]
    ld a, [hl]
    cp BAG_CACHE_SLOTS
    jr nz, .lookup
    xor a
    ld [hl], a
.free
    call BagSlotBit
    ld b, a
    ld a, [wBagVisibleSlots]
    ld c, a
    ld a, [wBagNextSlots]
    or c
    and b
    jr z, .allocate
    ld hl, wBagRenderSlot
    inc [hl]
    ld a, [hl]
    cp BAG_CACHE_SLOTS
    jr nz, .free
    ; Unexpected bulk inventory replacement: request a safe cache restart
    ; rather than recycling any tile still visible on the old page.
    ld a, 1
    ld [wBagCacheOverflow], a
    and a
    ret
.allocate
    ld a, b
    cpl
    ld c, a
    ld a, [wBagCachedHasQuantity]
    and c
    ld [wBagCachedHasQuantity], a
    ld a, [wBagValidSlots]
    or b
    ld [wBagValidSlots], a
    ld a, [wBagRenderSlot]
    ld e, a
    ld d, 0
    ld hl, wBagCachedItems
    add hl, de
    ld a, [wBagRowItem]
    ld [hl], a
    ld hl, wBagCachedQuantities
    add hl, de
    ld a, [wBagRowQuantity]
    ld [hl], a
    call .mark
    scf
    ret
.hit
    call .mark
    and a
    ret
.mark
    call BagSlotBit
    ld b, a
    ld a, [wBagNextSlots]
    or b
    ld [wBagNextSlots], a
    ret

RememberBagNameLength:
    ld a, [wDialogueHalfCursor]
    add b
    push af
    call BagRowTile
    ld c, a
    pop af
    sub c
    push af
    ld a, [wBagRenderSlot]
    ld e, a
    ld d, 0
    ld hl, wBagCachedNameTiles
    add hl, de
    pop af
    ld [hl], a
    ret

; Reuse complete row patterns without fetching names or composing any glyphs.
MapCachedBagRow:
    push de
    push hl
    ld a, [wBagRenderSlot]
    ld e, a
    ld d, 0
    push hl
    ld hl, wBagCachedNameTiles
    add hl, de
    ld a, [hl]
    pop hl
    push af
    call BagRowTile
    ld b, a
    pop af
    ld c, a
    and a
    jr z, .quantity
.name
    ld [hl], b
    inc hl
    inc b
    dec c
    jr nz, .name
.quantity
    pop hl
    push hl
    call BagSlotBit
    ld b, a
    ld a, [wBagCachedHasQuantity]
    and b
    jr z, .done
    ld bc, SCREEN_WIDTH + 8
    add hl, bc
    call BagQuantityTile
    ld [hli], a
    inc a
    ld [hl], a
.done
    pop hl
    pop de
    ret

FinishBagRow:
    ld a, [wBagStaging]
    and a
    call nz, UploadBagRow
    xor a
    ld [wBagStaging], a
    ret
RenderBagGlyph:
    ld a, [wBagMapOnly]
    and a
    jp z, PutStartMenuGlyph
    ld a, [wDialogueHalfCursor]
    xor 1
    ld [wDialogueHalfCursor], a
    ret
FlushBagGlyph:
    ld a, [wBagMapOnly]
    and a
    ret nz
    jp FlushMenuGlyph

; CommitMenuGlyph routes staged bag glyphs here through ROM0. B is a tile
; ID; the composed pair is copied to the row buffer, never to visible VRAM.
StageBagMenuGlyph::
    push bc
    ld a, [wBagRenderSlot]
    cp 4
    ld a, b
    jr nz, .nameOrContiguous
    cp BAG_SPARE_QUANTITY_TILE
    jr c, .nameOrContiguous
    sub BAG_SPARE_QUANTITY_TILE - BAG_NAME_TILES
    jr .offset
.nameOrContiguous
    push af
    call BagRowTile
    ld c, a
    pop af
    sub c
.offset
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    ld de, wBagRowData
    add hl, de
    ld de, wMenuGlyphData
    ld b, TILE_1BPP_SIZE
.copy
    ld a, [de]
    inc de
    ld [hli], a
    dec b
    jr nz, .copy
    pop bc
    ret

; The VBlank handler executes these transfers before any other VRAM work.
; LCD-off callers use the same copy routines immediately.
UploadBagRow:
    ld a, 1
    jr RequestBagTransfer
PublishBagWindow:
    ld a, [wBagVisibleSlots]
    and a
    jr nz, .body
    ; The unchanged header is installed once when opening the bag. Scrolling
    ; then only needs the list body, leaving enough VBlank budget for the ISR.
    ld a, 3
    call RequestBagTransfer
.body
    ld a, 2
RequestBagTransfer:
    ld [wBagTransferKind], a
    ldh a, [rLCDC]
    bit B_LCDC_ENABLE, a
    jr nz, .wait
    di
    call ExecuteBagTransfer
    ei
    ret
.wait
    call DelayFrame
    ld a, [wBagTransferKind]
    and a
    jr nz, .wait
    ret

ExecuteBagTransfer::
    ld a, [wBagTransferKind]
    cp 1
    jr nz, .map
    call CopyBagRowNow
    jr .done
.map
    cp 3
    jr nz, .body
    call CopyBagHeaderNow
    jr .done
.body
    call CopyBagWindowNow
.done
    xor a
    ld [wBagTransferKind], a
    ret

CopyBagRowNow:
    call BagRowTile
    sub $80
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld de, vFont
    add hl, de
    ; Save the real stack before using POP to expand 1bpp into 2bpp.
    ld b, h
    ld c, l
    ld hl, sp + 0
    ld a, l
    ldh [hSPTemp], a
    ld a, h
    ldh [hSPTemp + 1], a
    ld h, b
    ld l, c
    ld sp, wBagRowData
    ld b, BAG_ROW_TILES
.tile
    ld a, b
    cp BAG_QUANTITY_TILES
    jr nz, .copyTile
    ld a, [wBagRenderSlot]
    cp 4
    jr nz, .copyTile
    ld hl, vFont tile (BAG_SPARE_QUANTITY_TILE - $80)
.copyTile
REPT 3
    pop de
    ld [hl], e
    inc l
    ld [hl], e
    inc l
    ld [hl], d
    inc l
    ld [hl], d
    inc l
ENDR
    pop de
    ld [hl], e
    inc l
    ld [hl], e
    inc l
    ld [hl], d
    inc l
    ld [hl], d
    inc hl
    dec b
    jr nz, .tile
.copied
    ldh a, [hSPTemp]
    ld l, a
    ldh a, [hSPTemp + 1]
    ld h, a
    ld sp, hl
    ret

; The header is only needed on entry. Normal scrolling publishes rows 4..12
; and the popup footer together, with ample room for VBlank handler overhead.
CopyBagHeaderNow:
    ld c, 2
    ld b, 2
    jr CopyBagRect
CopyBagWindowNow:
    ld c, 4
    ld b, 9
CopyBagRect:
    ld hl, sp + 0
    ld a, l
    ldh [hSPTemp], a
    ld a, h
    ldh [hSPTemp + 1], a
    ld hl, wTileMap + 4
    ld de, SCREEN_WIDTH
    ld a, c
.sourceRow
    add hl, de
    dec a
    jr nz, .sourceRow
    ld sp, hl
    ldh a, [hAutoBGTransferDest]
    ld l, a
    ldh a, [hAutoBGTransferDest + 1]
    ld h, a
    ld a, c
REPT 5
    add a
ENDR
    add 4
    add l
    ld l, a
    jr nc, .row
    inc h
.row
REPT 7
    pop de
    ld [hl], e
    inc l
    ld [hl], d
    inc l
ENDR
    pop de
    ld [hl], e
    inc l
    ld [hl], d
    ld a, TILEMAP_WIDTH - 15
    add l
    ld l, a
    jr nc, .noCarry
    inc h
.noCarry
    add sp, 4
    dec b
    jr nz, .row
    ld a, [wBagTransferKind]
    cp 3
    jr z, .copied
    ; Below the list, only the popup's columns 13..19 can change.
    add sp, 9
    ld a, l
    add 9
    ld l, a
    ld b, 2
.footer
REPT 3
    pop de
    ld [hl], e
    inc l
    ld [hl], d
    inc l
ENDR
    pop de
    ld [hl], e
    dec b
    jr z, .copied
    add sp, 12
    ld a, l
    add TILEMAP_WIDTH - 19 + 13
    ld l, a
    jr nc, .footer
    inc h
    jr .footer
.copied
    ldh a, [hSPTemp]
    ld l, a
    ldh a, [hSPTemp + 1]
    ld h, a
    ld sp, hl
    ret

; B = first tile, DE = plain encoded string, HL = tilemap destination.
; All item-name bold IDs are normalized by the shared glyph lookup.
PrintBagHalfWidthString:
	xor a
	ld [wDialogueHalfCursor], a
.loop
	ld a, [de]
	cp '@'
	jr z, .done
	ld c, a
	call RenderBagGlyph
	ld [hl], b
	ld a, [wDialogueHalfCursor]
	and a
	jr nz, .next
	inc hl
	inc b
.next
	inc de
	jr .loop
.done
	ld a, [wDialogueHalfCursor]
	and a
	ret z
	jp FlushBagGlyph

; A = quantity 1..99, B = first quantity tile, HL = tilemap destination.
PrintBagQuantity:
	push af
	xor a
	ld [wDialogueHalfCursor], a
	ld c, '×'
	call RenderBagGlyph
	ld [hl], b
	pop af
	ld d, 0
.tens
	cp 10
	jr c, .digits
	sub 10
	inc d
	jr .tens
.digits
	push af
	ld a, d
	and a
	ld c, ' '
	jr z, .drawTens
	add '0'
	ld c, a
.drawTens
	call RenderBagGlyph
	ld [hl], b
	inc hl
	inc b
	pop af
	add '0'
	ld c, a
	call RenderBagGlyph
	ld [hl], b
	jp FlushBagGlyph

DrawHalfWidthBagActions::
	xor a
	ld [wBagMapOnly], a
	ldh a, [hAutoBGTransferEnabled]
	push af
	xor a
	ldh [hAutoBGTransferEnabled], a
	hlcoord 13, 10
	lb bc, 3, 5
	call TextBoxBorder
	hlcoord 15, 11
	ld de, .use
	ld b, BAG_USE_TILE
	call PrintBagHalfWidthString
	hlcoord 15, 13
	ld de, .toss
	ld b, BAG_TOSS_TILE
	call PrintBagHalfWidthString
	pop af
	ldh [hAutoBGTransferEnabled], a
	jp UpdateSprites
.use
	db "USE@"
.toss
	db "TOSS@"
