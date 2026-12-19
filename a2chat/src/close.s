;
; cc65 close(), with the file buffer released even when MLI CLOSE fails.
; Stdio marks the FILE closed before calling here. If we skip iobuf_free,
; the one FILEIO buffer stays in use and every later fopen returns ENOMEM.
; A failed CLOSE is retried; iobuf_reclaim closes whatever is still open.
;
        .export         _close
        .import         closedirect, freebuffer, getfd, fdtab
        .import         __mappederrno, __directerrno
        .include        "errno.inc"

        .code

_close:
        jsr     getfd
        bcs     errno
        sty     slot
        bmi     device
        ; The CoGS network disk sometimes fails the flush with $27
        ; (I/O error). ProDOS then keeps the file open, and its buffer
        ; ($BA00) marked busy, so every later OPEN fails with $56. Try
        ; again after a pause; the error is usually gone by then.
        lda     #4
        sta     tries
again:  ldy     slot
        lda     fdtab,y         ; FD::REF_NUM
        jsr     closedirect
        sta     mlierr
        beq     done
        dec     tries
        beq     done
        ldx     #$00            ; about 0.3 s
        ldy     #$00
:       dey
        bne     :-
        dex
        bne     :-
        beq     again
done:   ldy     slot
        jmp     release
device: lda     #$00
        sta     mlierr
release:
        lda     #$00
        sta     fdtab,y
        jsr     freebuffer
        lda     mlierr
        jmp     __mappederrno

errno:  jmp     __directerrno

        .bss
slot:   .res    1
mlierr: .res    1
tries:  .res    1
