; function that displays the start menu
DrawStartMenu::
	ldh a, [hAutoBGTransferEnabled]
	push af
	xor a
	ldh [hAutoBGTransferEnabled], a
	ld a, 1
	ld [wStartMenuHalfWidth], a
	call DrawStartMenuCommon
	pop af
	ldh [hAutoBGTransferEnabled], a
	ret
DrawStartMenuCommon:
	ld a, START_MENU_TILE_FIRST
	ld [wStartMenuNextTile], a
	CheckEvent EVENT_GOT_POKEDEX
; menu with pokedex
	hlcoord 10, 0
	ld b, $0e
	ld c, $08
	jr nz, .drawTextBoxBorder
; shorter menu if the player doesn't have the pokedex
	hlcoord 10, 0
	ld b, $0c
	ld c, $08
.drawTextBoxBorder
	call TextBoxBorder
	ld a, PAD_DOWN | PAD_UP | PAD_START | PAD_B | PAD_A
	ld [wMenuWatchedKeys], a
	ld a, $02
	ld [wTopMenuItemY], a ; Y position of first menu choice
	ld a, $0b
	ld [wTopMenuItemX], a ; X position of first menu choice
	ld a, [wBattleAndStartSavedMenuItem] ; remembered menu selection from last time
	ld [wCurrentMenuItem], a
	ld [wLastMenuItem], a
	xor a
	ld [wMenuWatchMovingOutOfBounds], a
	ld hl, wStatusFlags5
	set BIT_NO_TEXT_DELAY, [hl]
	hlcoord 12, 2
	CheckEvent EVENT_GOT_POKEDEX
; case for not having pokedex
	ld a, $06
	jr z, .storeMenuItemCount
; case for having pokedex
	ld de, StartMenuPokedexText
	call PrintStartMenuItem
	ld a, $07
.storeMenuItemCount
	ld [wMaxMenuItem], a ; number of menu items
	ld de, StartMenuPokemonText
	call PrintStartMenuItem
	ld de, StartMenuItemText
	call PrintStartMenuItem
	ld de, wPlayerName ; player's name
	call PrintStartMenuName
	ld a, [wStatusFlags4]
	bit BIT_LINK_CONNECTED, a
; case for not using link feature
	ld de, StartMenuSaveText
	jr z, .printSaveOrResetText
; case for using link feature
	ld de, StartMenuResetText
.printSaveOrResetText
	call PrintStartMenuItem
	ld de, StartMenuOptionText
	call PrintStartMenuItem
	ld de, StartMenuExitText
	call PrintStartMenuItem
	ld hl, wStatusFlags5
	res BIT_NO_TEXT_DELAY, [hl]
	xor a
	ld [wStartMenuHalfWidth], a
	ret

; Submenus need the normal font, including the lowercase tiles overwritten
; by our labels. Save a normal-font background for their screen restore paths.
; Keep automatic tilemap transfer disabled until the matching font is loaded.
RestoreStartMenuFont::
	ldh a, [hAutoBGTransferEnabled]
	push af
	xor a
	ld [wBagItemFontPending], a
	ldh [hAutoBGTransferEnabled], a
	ld [wStartMenuHalfWidth], a
	call DrawStartMenuCommon
	call LoadFontTilePatterns
	pop af
	ldh [hAutoBGTransferEnabled], a
	ret

StartMenuPokedexText:
	db_text "<b>POKéDEX</b>@"

StartMenuPokemonText:
	db_text "<b>POKéMON</b>@"

StartMenuItemText:
	db_text "<b>ITEM</b>@"

StartMenuSaveText:
	db_text "<b>SAVE</b>@"

StartMenuResetText:
	db_text "<b>RESET</b>@"

StartMenuExitText:
	db_text "<b>EXIT</b>@"

StartMenuOptionText:
	db_text "<b>OPTION</b>@"

PrintStartMenuName:
	ld a, [wStartMenuNextTile]
	push af
	call PrintStartMenuItem
	pop af
	add 4 ; reserve the full name slot even for a short name
	ld [wStartMenuNextTile], a
	ret

BeginHalfWidthBag::
	ld a, [wHalfWidthBag]
	and a
	ret nz
	xor a
	ld [wBagValidSlots], a
	ld [wBagVisibleSlots], a
	ld [wBagStaging], a
	ld [wBagTransferKind], a
	ld [wBagItemFontPending], a
	farcall ResetDynamicDialogue
	call DrawStartMenu
	call SaveScreenTilesToBuffer2
	ld a, 1
	ld [wHalfWidthBag], a
	ret

; Leave the bag before item effects, preserving the half-width Start Menu.
; Dialogue can now reuse its tiles without disturbing any visible bag rows.
EndHalfWidthBag::
	ld a, [wHalfWidthBag]
	and a
	ret z
	xor a
	ld [wHalfWidthBag], a
	ld a, [wCurrentMenuItem]
	push af
	call LoadScreenTilesFromBuffer2
	call UpdateSprites
	call Delay3
	pop af
	ld [wCurrentMenuItem], a
	ld a, 1
	ld [wBagItemFontPending], a
	ldh [hAutoBGTransferEnabled], a
	ret

PrintStartMenuItem:
	push hl
	ld a, [wStartMenuHalfWidth]
	and a
	jr z, .static
	xor a
	ld [wDialogueHalfCursor], a
	ld a, [wStartMenuNextTile]
	ld b, a
.character
	ld a, [de]
	cp '@'
	jr z, .endHalfWidth
	ld c, a
	call PutStartMenuGlyph
	ld a, b
	ld [hl], a
	ld a, [wDialogueHalfCursor]
	and a
	jr nz, .next
	inc hl
	inc b
.next
	inc de
	jr .character
.endHalfWidth
	; B already points at the next tile after an even-length string.
	; An odd-length string also owns the tile containing its final left half.
	ld a, [wDialogueHalfCursor]
	and a
	call nz, FlushMenuGlyph
	add b
	ld [wStartMenuNextTile], a
	jr .done
.static
	call PlaceString
.done
	pop hl
	ld de, SCREEN_WIDTH * 2
	add hl, de
	ret
