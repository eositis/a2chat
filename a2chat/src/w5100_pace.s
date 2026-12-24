; IIc Plus W5100 data-port wait. Slot 4 stays at 4 MHz, and MegaFlash
; publishes the next data byte on the cycle before the 6502 reads it.
; The overlay calls these; the routine stays here so the NIC hole does
; not have to hold it.
;
; 65C02. Preserves A, X, and Y. iic_plus starts at 0 because BSS is
; cleared. A second note leaves the flag nonzero.

.pc02

.export _w5100_note_iic
.export _w5100_pace

.bss
iic_plus: .res 1

.code

; $FBB3 == 6, $FBC0 != $E0, $FBBF == 5 is an IIc Plus.
; $FBBF == 4 is a ROM 4 IIc at 1 MHz. $FBC0 == $E0 is a IIe.
_w5100_note_iic:
	pha
	lda	$FBB3
	cmp	#6
	bne	@done
	lda	$FBC0
	cmp	#$E0
	beq	@done
	lda	$FBBF
	cmp	#5
	bne	@done
	inc	iic_plus
@done:	pla
	rts

; ldy #80 is about 400 cycles: 100 us at 4 MHz. Other machines
; only test the flag.
_w5100_pace:
	pha
	lda	iic_plus
	beq	@rest
	phx
	phy
	ldy	#80
:	dey
	bne	:-
	ply
	plx
@rest:	pla
	rts
