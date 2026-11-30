TextBoxBorder::
	homecall TextBoxBorder_
	ret

PlaceString::
	push hl

PlaceNextChar::
	ld a, [de]
	cp '@'
	jr nz, .NotTerminator
	ld b, h
	ld c, l
	pop hl
	ret

.NotTerminator
	cp '<NEXT>'
	jr nz, .NotNext
	ld bc, 2 * SCREEN_WIDTH
	ldh a, [hUILayoutFlags]
	bit BIT_SINGLE_SPACED_LINES, a
	jr z, .ok
	ld bc, SCREEN_WIDTH
.ok
	pop hl
	add hl, bc
	push hl
	jp NextChar

.NotNext
	cp '<LINE>'
	jr nz, .NotLine
	pop hl
	hlcoord 1, 16
	call OffsetDialogueText
	push hl
	jp NextChar

.NotLine
	cp $df ; packed three-dot glyph
	jr z, .PackedDots
	cp $e1 ; <PK>
	jr z, .PackedPK
	cp $e2 ; <MN>
	jr z, .PackedMN
	; In the static font these are one-tile contractions. Dialogue has
	; separate four-pixel apostrophe and letter glyphs instead.
	cp $bb ; 'd
	jr c, .NotContraction
	cp $c0 ; after 'v
	jr c, .Contraction
	cp $e4 ; 'r
	jr c, .NotContraction
	cp $e6 ; after 'm
	jr nc, .NotContraction
.Contraction
	call IsHalfWidthDialogueCell
	jr nc, .NotContraction
	ld a, $e0 ; apostrophe
	call PrintDialogueCharacter
	ld a, [de]
	cp $e4
	jr c, .firstGroup
	sub $e4
	add 5
	jr .letterIndex
.firstGroup
	sub $bb
.letterIndex
	push hl
	ld l, a
	ld h, 0
	ld bc, DialogueContractionLetters
	add hl, bc
	ld a, [hl]
	pop hl
	jp .printGlyph
.PackedDots
	call IsHalfWidthDialogueCell
	jr nc, .NotContraction
	ld a, '.'
	call PrintDialogueCharacter
	ld a, '.'
	call PrintDialogueCharacter
	ld a, '.'
	jp .printGlyph
.PackedPK
	call IsHalfWidthDialogueCell
	jr nc, .NotContraction
	ld a, 'P'
	call PrintDialogueCharacter
	ld a, 'K'
	jp .printGlyph
.PackedMN
	call IsHalfWidthDialogueCell
	jr nc, .NotContraction
	ld a, 'M'
	call PrintDialogueCharacter
	ld a, 'N'
	jp .printGlyph
.NotContraction
	ld a, [de]

; Check against a dictionary
	dict '<NULL>',    NullChar
	dict '<SCROLL>',  _ContTextNoPause
	dict '<_CONT>',   _ContText
	dict '<PARA>',    Paragraph
	dict '<PAGE>',    PageChar
	dict '<PLAYER>',  PrintPlayerName
	dict '<RIVAL>',   PrintRivalName
	dict '#',         PlacePOKe
	dict '<PC>',      PCChar
	dict '<JUNIOR>',  RocketChar
	dict '<TM>',      TMChar
	dict '<TRAINER>', TrainerChar
	dict '<CONT>',    ContText
	dict '<……>',      SixDotsChar
	dict '<DONE>',    DoneText
	dict '<PROMPT>',  PromptText
	dict '<PKMN>',    PlacePKMN
	dict '<DEXEND>',  PlaceDexEnd
	dict '<TARGET>',  PlaceMoveTargetsName
	dict '<USER>',    PlaceMoveUsersName

.printGlyph
	call PrintDialogueCharacter

NextChar::
	inc de
	jp PlaceNextChar

PrintDialogueCharacter:
	call PutTextGlyph
	homecall AdvanceDialogueCursor
	jp PrintLetterDelay

DialogueContractionLetters:
	db "dlstvrm"

; Carry if HL points to an active half-width dialogue text cell.
IsHalfWidthDialogueCell:
	ld a, [wDynamicDialogue]
	and a
	ret z
	ld a, [wDialogueSavedScreens]
	bit 2, a ; a popup over dialogue prints with the regular font
	ret nz
	ld a, h
	cp HIGH(wTileMap + 14 * SCREEN_WIDTH + 1)
	jr nz, .bottom
	ld a, l
	sub LOW(wTileMap + 14 * SCREEN_WIDTH + 1)
	cp 18
	jr c, .yes
.bottom
	ld a, h
	cp HIGH(wTileMap + 16 * SCREEN_WIDTH + 1)
	jr nz, .no
	ld a, l
	sub LOW(wTileMap + 16 * SCREEN_WIDTH + 1)
	cp 18
	jr c, .yes
.no
	and a ; clear carry
	ret
.yes
	scf
	ret

NullChar::
	ld b, h
	ld c, l
	pop hl
	; A "<NULL>" character in a printed string
	; displays an error message with the current value
	; of hTextID in decimal format.
	; This is a debugging leftover.
	ld de, TextIDErrorText
	dec de
	ret

TextIDErrorText:: ; "[hTextID] ERROR."
	text_far _TextIDErrorText
	text_end

MACRO print_name
	push de
	ld de, \1
	jr PlaceCommandCharacter
ENDM

PrintPlayerName:: print_name wPlayerName
PrintRivalName::  print_name wRivalName

TrainerChar:: print_name TrainerCharText
TMChar::      print_name TMCharText
PCChar::      print_name PCCharText
RocketChar::  print_name wJuniorName
PlacePOKe::   print_name PlacePOKeText
SixDotsChar:: print_name SixDotsCharText
PlacePKMN::   print_name PlacePKMNText

PlaceMoveTargetsName::
	ldh a, [hWhoseTurn]
	xor 1
	jr PlaceMoveUsersName.place

PlaceMoveUsersName::
	ldh a, [hWhoseTurn]

.place:
	push de
	and a
	jr nz, .enemy

	ld de, wBattleMonNick
	jr PlaceCommandCharacter

.enemy
	ld de, EnemyText
	call PlaceString
	ld h, b
	ld l, c
	ld de, wEnemyMonNick
	; fallthrough

PlaceCommandCharacter::
	call PlaceString
	ld h, b
	ld l, c
	pop de
	inc de
	jp PlaceNextChar

TMCharText::      db_text "<b>TM</b>@"
TrainerCharText:: db "TRAINER@"
PCCharText::      db "PC@"
RocketCharText::  db "ROCKET@"
PlacePOKeText::   db_text "<b>POKé</b>@"
SixDotsCharText:: db "..@"
EnemyText::       db "Enemy @"
PlacePKMNText::   db "<PK><MN>@"

ContText::
	push de
	ld b, h
	ld c, l
	ld hl, ContCharText
	call TextCommandProcessor
	ld h, b
	ld l, c
	pop de
	inc de
	jp PlaceNextChar

ContCharText::
	text_far _ContCharText
	text_end

PlaceDexEnd::
	ld [hl], '.'
	pop hl
	ret

PromptText::
	ld a, [wLinkState]
	cp LINK_STATE_BATTLING
	jp z, .ok
	call ShowDialogueArrow
.ok
	call ProtectedDelay3
	call ManualTextScroll
	call HideDialogueArrow

DoneText::
	pop hl
	ld de, .stop
	dec de
	ret

.stop:
	text_end

Paragraph::
	push de
	call ShowDialogueArrow
	call ProtectedDelay3
	call ManualTextScroll
	call HideDialogueArrow
	farcall ClearDialogueText
	ld c, 20
	call DelayFrames
	pop de
	hlcoord 1, 14
	call OffsetDialogueText
	jp NextChar

PageChar::
	push de
	call ShowDialogueArrow
	call ProtectedDelay3
	call ManualTextScroll
	call HideDialogueArrow
	hlcoord 1, 10
	lb bc, 7, 18
	call ClearScreenArea
	ld c, 20
	call DelayFrames
	pop de
	pop hl
	hlcoord 1, 11
	push hl
	jp NextChar

_ContText::
	call ShowDialogueArrow
	call ProtectedDelay3
	push de
	call ManualTextScroll
	pop de
	call HideDialogueArrow
_ContTextNoPause::
	push de
	call ScrollTextUpOneLine
	call ScrollTextUpOneLine
	hlcoord 1, 16
	call OffsetDialogueText
	pop de
	jp NextChar

; move both rows of text in the normal text box up one row
; always called twice in a row
; first time, copy the two rows of text to the "in between" rows that are usually empty
; second time, copy the bottom row of text into the top row of text
ScrollTextUpOneLine::
	farjp ScrollDialogueText

; Offset a normal dialogue cursor by the portrait and its one-column gutter.
; Preserve DE (the string pointer) and BC.
OffsetDialogueText::
	ld a, [wDialogueFace]
	and a
	ret z
	ld a, FACE_TEXT_OFFSET
	add l
	ld l, a
	ret nc
	inc h
	ret

ProtectedDelay3::
	push bc
	call Delay3
	pop bc
	ret

TextCommandProcessor::
	ld a, [wLetterPrintingDelayFlags]
	push af
	set BIT_TEXT_DELAY, a
	ld e, a
	ldh a, [hClearLetterPrintingDelayFlags]
	xor e
	ld [wLetterPrintingDelayFlags], a
	ld a, c
	ld [wTextDest], a
	ld a, b
	ld [wTextDest + 1], a

NextTextCommand::
	ld a, [hli]
	cp TX_END
	jr nz, .TextCommand
	pop af
	ld [wLetterPrintingDelayFlags], a
	ret

.TextCommand:
	push hl
	cp TX_FACE
	jp z, TextCommand_FACE
	cp TX_FAR
	jp z, TextCommand_FAR
	cp TX_SOUND_POKEDEX_RATING
	jp nc, TextCommand_SOUND
	ld hl, TextCommandJumpTable
	push bc
	add a
	ld b, 0
	ld c, a
	add hl, bc
	pop bc
	ld a, [hli]
	ld h, [hl]
	ld l, a
	jp hl

TextCommand_BOX::
; draw a box (height, width)
	pop hl
	ld a, [hli]
	ld e, a
	ld a, [hli]
	ld d, a
	ld a, [hli]
	ld b, a
	ld a, [hli]
	ld c, a
	push hl
	ld h, d
	ld l, e
	call TextBoxBorder
	pop hl
	jr NextTextCommand

TextCommand_START::
; write text until "@"
	pop hl
	ld d, h
	ld e, l
	ld h, b
	ld l, c
	call PlaceString
	ld h, d
	ld l, e
	inc hl
	jr NextTextCommand

TextCommand_RAM::
; write text from a ram address (little endian)
	pop hl
	ld a, [hli]
	ld e, a
	ld a, [hli]
	ld d, a
	push hl
	ld h, b
	ld l, c
	call PlaceString
	pop hl
	jr NextTextCommand

TextCommand_BCD::
; write bcd from address, typically ram
	pop hl
	ld a, [hli]
	ld e, a
	ld a, [hli]
	ld d, a
	ld a, [hli]
	push hl
	ld h, b
	ld l, c
	ld c, a
	call PrintBCDNumber
	ld b, h
	ld c, l
	pop hl
	jr NextTextCommand

TextCommand_MOVE::
; move to a new tile
	pop hl
	ld a, [hli]
	ld [wTextDest], a
	ld c, a
	ld a, [hli]
	ld [wTextDest + 1], a
	ld b, a
	jp NextTextCommand

TextCommand_LOW::
; write text at (1,16)
	pop hl
	call DialogueBottomCursor
	jp NextTextCommand

TextCommand_PROMPT_BUTTON::
; wait for button press; show arrow
	ld a, [wLinkState]
	cp LINK_STATE_BATTLING
	jp z, TextCommand_WAIT_BUTTON
	call ShowDialogueArrow
	push bc
	call ManualTextScroll ; blink arrow and wait for A or B to be pressed
	pop bc
	call HideDialogueArrow
	pop hl
	jp NextTextCommand

TextCommand_SCROLL::
; pushes text up two lines and sets the BC cursor to the border tile
; below the first character column of the text box.
	call HideDialogueArrow
	call ScrollTextUpOneLine
	call ScrollTextUpOneLine
	pop hl
	call DialogueBottomCursor
	jp NextTextCommand

TextCommand_START_ASM::
; run assembly code
	pop hl
	ld de, NextTextCommand
	push de
	jp hl

TextCommand_NUM::
; print a number
	pop hl
	ld a, [hli]
	ld e, a
	ld a, [hli]
	ld d, a
	ld a, [hli]
	push hl
	ld h, b
	ld l, c
	ld b, a
	and $0f
	ld c, a
	ld a, b
	and $f0
	swap a
	set BIT_LEFT_ALIGN, a
	ld b, a
	call PrintNumber
	ld b, h
	ld c, l
	pop hl
	jp NextTextCommand

TextCommand_PAUSE::
; wait for button press or 30 frames
	push bc
	call Joypad
	ldh a, [hJoyHeld]
	and PAD_A | PAD_B
	jr nz, .done
	ld c, 30 ; half a second
	call DelayFrames
.done
	pop bc
	pop hl
	jp NextTextCommand

TextCommand_SOUND::
; play a sound effect from TextCommandSounds
	pop hl
	push bc
	dec hl
	ld a, [hli]
	ld b, a ; b = text command number that got us here
	push hl
	ld hl, TextCommandSounds
.loop
	ld a, [hli]
	cp b
	jr z, .play
	inc hl
	jr .loop

.play
	cp TX_SOUND_CRY_NIDORINO
	jr z, .pokemonCry
	cp TX_SOUND_CRY_PIDGEOT
	jr z, .pokemonCry
	cp TX_SOUND_CRY_DEWGONG
	jr z, .pokemonCry
	ld a, [hl]
	call PlaySound
	call WaitForSoundToFinish
	pop hl
	pop bc
	jp NextTextCommand

.pokemonCry
	push de
	ld a, [hl]
	call PlayCry
	pop de
	pop hl
	pop bc
	jp NextTextCommand

TextCommandSounds::
	db TX_SOUND_GET_ITEM_1,           SFX_GET_ITEM_1 ; actually plays SFX_LEVEL_UP when the battle music engine is loaded
	db TX_SOUND_CAUGHT_MON,           SFX_CAUGHT_MON
	db TX_SOUND_POKEDEX_RATING,       SFX_POKEDEX_RATING ; unused
	db TX_SOUND_GET_ITEM_1_DUPLICATE, SFX_GET_ITEM_1 ; unused
	db TX_SOUND_GET_ITEM_2,           SFX_GET_ITEM_2
	db TX_SOUND_GET_KEY_ITEM,         SFX_GET_KEY_ITEM
	db TX_SOUND_DEX_PAGE_ADDED,       SFX_DEX_PAGE_ADDED
	db TX_SOUND_CRY_NIDORINO,         NIDORINO ; used in OakSpeech
	db TX_SOUND_CRY_PIDGEOT,          PIDGEOT  ; used in SaffronCityPidgeotText
	db TX_SOUND_CRY_DEWGONG,          DEWGONG  ; unused

TextCommand_DOTS::
; wait for button press or 30 frames while printing "…"s
	pop hl
	ld a, [hli]
	ld d, a
	push hl
	ld h, b
	ld l, c

.loop
	ld a, '.'
	call PutTextGlyph
	homecall AdvanceDialogueCursor
	push de
	call Joypad
	pop de
	ldh a, [hJoyHeld] ; joypad state
	and PAD_A | PAD_B
	jr nz, .next ; if so, skip the delay
	ld c, 10
	call DelayFrames
.next
	dec d
	jr nz, .loop

	ld b, h
	ld c, l
	pop hl
	jp NextTextCommand

TextCommand_WAIT_BUTTON::
; wait for button press; don't show arrow
	push bc
	call ManualTextScroll
	pop bc
	pop hl
	jp NextTextCommand

TextCommand_FAR::
; write text from a different bank (little endian)
	pop hl
	ldh a, [hLoadedROMBank]
	push af

	ld a, [hli]
	ld e, a
	ld a, [hli]
	ld d, a
	ld a, [hli]

	ldh [hLoadedROMBank], a
	ld [rROMB], a

	push hl
	ld l, e
	ld h, d
	call TextCommandProcessor
	pop hl

	pop af
	ldh [hLoadedROMBank], a
	ld [rROMB], a
	jp NextTextCommand

TextCommandJumpTable::
; entries correspond to TX_* constants (see macros/scripts/text.asm)
	dw TextCommand_START         ; TX_START
	dw TextCommand_RAM           ; TX_RAM
	dw TextCommand_BCD           ; TX_BCD
	dw TextCommand_MOVE          ; TX_MOVE
	dw TextCommand_BOX           ; TX_BOX
	dw TextCommand_LOW           ; TX_LOW
	dw TextCommand_PROMPT_BUTTON ; TX_PROMPT_BUTTON
	dw TextCommand_SCROLL        ; TX_SCROLL
	dw TextCommand_START_ASM     ; TX_START_ASM
	dw TextCommand_NUM           ; TX_NUM
	dw TextCommand_PAUSE         ; TX_PAUSE
	dw TextCommand_SOUND         ; TX_SOUND_GET_ITEM_1 (also handles other TX_SOUND_* commands)
	dw TextCommand_DOTS          ; TX_DOTS
	dw TextCommand_WAIT_BUTTON   ; TX_WAIT_BUTTON
	; greater TX_* constants are handled directly by NextTextCommand

TextCommand_FACE::
	pop hl
	ld a, [hli]
	ld e, a
	push hl
	farcall SetDialogueFace
	call DialogueTopCursor
	pop hl
	jp NextTextCommand

DialogueTopCursor::
	push hl
	hlcoord 1, 14
	jr DialogueCursor

DialogueBottomCursor::
	push hl
	hlcoord 1, 16
DialogueCursor::
	call OffsetDialogueText
	ld b, h
	ld c, l
	pop hl
	ret

ShowDialogueArrow::
	push hl
	push bc
	farcall ShowDialogueArrow_
	pop bc
	pop hl
	ret

HideDialogueArrow::
	push hl
	push bc
	farcall HideDialogueArrow_
	pop bc
	pop hl
	ret
