format ELF64

include 'rio.inc'

extrn printf
extrn fprintf
extrn calloc
extrn free
extrn stderr

section '.text' executable

public main

main:
	push rbx
	push rbp
	push r12
	push r13
	push r14
	push r15
	sub	rsp, 24
	xor	ebp, ebp

	lea	rax, [default_path]
	cmp	edi, 1
	jle	.have_path
	mov	rax, [rsi + 8]
.have_path:
	mov	[path], rax

	mov	rdi, rax
	xor	esi, esi
	lea	rdx, [file_data]
	call plt rio_read
	test eax, eax
	jnz .read_failed
	mov	rdi, [file_data]
	call plt rio_file_data_bytes
	mov	rbx, rax ; rbx = start of text
	mov	rdi, [file_data]
	call plt rio_file_data_size
	lea	r13, [rbx + rax] ; r13 = end of text

	; allocate: rows = (size + 64) & -16, IDs < rows - 32
	lea	rdi, [rax + 64]
	and	rdi, -16
	mov	[rows], rdi
	lea	eax, [rdi - 32]
	mov	[limit], eax
	inc	rdi
	mov	esi, 28
	call plt calloc
	test rax, rax
	jz .out_of_memory
	mov	rbp, rax ; rbp = adj
	mov	rcx, [rows]
	shl	rcx, 4
	add	rax, rcx
	mov	[dist_a], rax
	mov	rcx, [rows]
	lea	rax, [rax + rcx*4]
	mov	[dist_b], rax
	lea	rax, [rax + rcx*4]
	mov	[queue], rax

	mov	eax, '0'
	vpbroadcastb xmm6, eax
	mov	eax, 9
	vpbroadcastb xmm7, eax
	mov	r12, rbx
	xor	r15d, r15d ; r15d = highest light ID
.line:
	cmp	r12, r13
	jae	.parsed
	cmp	byte [r12], ' '
	ja .head
	inc	r12 ; whitespace
	jmp	.line
.head:
	call parse_number
	jc .bad_id
	mov	r14d, eax; r14d = the line's light
	cmp	cl, '-'
	jne	.expected_dash
.neighbour:
	inc	r12 ; past '-' or ','
	call parse_number
	jc .bad_id
	cmp	eax, r14d
	je .self_wire
	mov	edi, r14d
	mov	esi, eax
	call add_wire
	jc .too_many_wires
	cmp	cl, ','
	je .neighbour
	cmp	cl, ' ' ; CR, LF, or 0 at the end of the text
	jbe .line
	jmp .unexpected


.parsed:
	xor	esi, esi ; ID of the block's first row
	mov	r9, rbp
	xor	r12d, r12d ; r12d = lights
	xor	r8d, r8d ; corners found
.scan:
	vmovdqu32 zmm0, [r9]
	vptestmd k1, zmm0, zmm0
	kmovw eax, k1
	mov	edx, eax
	and	edx, 0x1111
	popcnt edx, edx
	add	r12d, edx
	mov	edx, eax
	shr	edx, 1
	andn edx, edx, eax
	and	edx, 0x2222
.corner:
	tzcnt ecx, edx
	jc .scan_next
	cmp	r8d, 4
	jae .bad_corners
	shr	ecx, 2
	add	ecx, esi
	mov	[rsp + r8*4], ecx
	inc	r8d
	blsr edx, edx
	jmp	.corner
.scan_next:
	add	r9, 64
	add	esi, 4
	cmp	esi, r15d
	jbe .scan
	cmp	r8d, 4
	jne .bad_corners

	mov	edi, [rsp]
	mov	rsi, [dist_a]
	call bfs
	cmp	eax, r12d
	jne .disconnected
	mov	r9, [dist_a]
	or	r14d, -1 ; r14d = dist_a[B] = n (levels are +1)
	mov	edx, 3
.pick_b:
	mov ecx, [rsp + rdx*4]
	mov eax, [r9 + rcx*4]
	cmp eax, r14d
	cmovb r14d, eax
	cmovb r13d, ecx ; r13d = B
	dec	edx
	jnz	.pick_b
	mov	edi, r13d
	mov	rsi, [dist_b]
	call bfs

	; centre: dist_a == dist_b == n, 16 lights at a time
	vpbroadcastd zmm1, r14d
	mov	rdi, [dist_a]
	mov	rsi, [dist_b]
	xor	ecx, ecx
	xor	r8d, r8d ; matches
.centre:
	vpcmpeqd k1, zmm1, [rdi + rcx*4]
	vpcmpeqd k1{k1}, zmm1, [rsi + rcx*4]
	kmovw eax, k1
	popcnt edx, eax
	add	r8d, edx
	tzcnt eax, eax
	jc .centre_next
	lea	r13d, [rcx + rax]
.centre_next:
	add	ecx, 16
	cmp	ecx, r15d
	jbe .centre
	vzeroupper
	cmp	r8d, 1
	jne .no_centre

	lea	rdi, [fmt_part1]
	mov	esi, r13d
	xor	eax, eax
	call plt printf

	mov	rdi, [dist_a]
	mov	rsi, [dist_b]
	mov	edx, r14d
	mov	rcx, [rows]
	call part2 ; part2.inc
	jc .fail
	mov	rsi, rax
	lea	rdi, [fmt_part2]
	xor	eax, eax
	call plt printf
	xor	r15d, r15d ; exit code
	jmp	.cleanup

.read_failed:
	call plt rio_last_error_message
	mov	rcx, rax
	mov	rdi, [stderr]
	lea	rsi, [fmt_read_failed]
	mov	rdx, [path]
	xor	eax, eax
	call plt fprintf
	mov	eax, 1
	jmp	.return

.bad_id:
	lea	rcx, [msg_bad_id]
	jmp	.fail_at
.expected_dash:
	lea	rcx, [msg_expected_dash]
	jmp	.fail_at
.self_wire:
	lea	rcx, [msg_self_wire]
	jmp	.fail_at
.too_many_wires:
	lea	rcx, [msg_too_many_wires]
	jmp	.fail_at
.unexpected:
	lea	rcx, [msg_unexpected]
.fail_at:
	mov	r8, r12
	sub	r8, rbx
	lea	rsi, [fmt_fail_at]
	jmp	.print_error

.out_of_memory:
	lea	rcx, [msg_out_of_memory]
	jmp	.fail
.bad_corners:
	lea	rcx, [msg_bad_corners]
	jmp	.fail
.disconnected:
	lea	rcx, [msg_disconnected]
	jmp	.fail
.no_centre:
	lea	rcx, [msg_no_centre]
.fail:
	lea	rsi, [fmt_fail]
.print_error:
	vzeroupper
	mov	rdi, [stderr]
	mov	rdx, [path]
	xor	eax, eax
	call plt fprintf
	mov	r15d, 1

.cleanup:
	mov	rdi, rbp
	call plt free
	mov	rdi, [file_data]
	call plt rio_file_data_free
	mov	eax, r15d

.return:
	add	rsp, 24
	pop	r15
	pop	r14
	pop	r13
	pop	r12
	pop	rbp
	pop	rbx
	ret

parse_number:
	mov	rax, r13
	sub	rax, r12
	mov	ecx, 8
	cmp	rax, rcx
	cmovae eax, ecx
	or edx, -1
	bzhi edx, edx, eax
	kmovb k1, edx
	vmovdqu8 xmm0{k1}{z}, [r12]
	vmovq rcx, xmm0
	vpsubb xmm0, xmm0, xmm6
	vpcmpub k2, xmm0, xmm7, 2 ; byte - '0' <= 9 unsigned: a digit
	kmovb edx, k2
	not edx
	tzcnt edx, edx ; edx = digit count L
	lea eax, [rdx - 1]
	cmp eax, 7 ; CF if 1 <= L <= 7
	jae .bad
	add r12, rdx
	shl edx, 3
	shrx rcx, rcx, rdx ; cl = terminator
	neg edx
	add edx, 64
	vmovd xmm1, edx
	vpsllq xmm0, xmm0, xmm1
	vpmaddubsw xmm0, xmm0, dqword [pairs_10_1]
	vpmaddwd xmm0, xmm0, dqword [pairs_100_1]
	vpackusdw xmm0, xmm0, xmm0
	vpmaddwd xmm0, xmm0, dqword [pairs_10000_1]
	vmovd eax, xmm0
	cmp eax, [limit] ; CF iff ID < limit
	cmc
	ret
.bad:
	stc
	ret

add_wire:
	call link
	jc link.done
	xchg edi, esi

link:
	cmp edi, r15d
	cmova r15d, edi
	mov eax, edi
	shl rax, 4
	add rax, rbp
	lea r10d, [rsi + 1]
	vpbroadcastd xmm1, r10d
	vmovdqu	xmm0, [rax]
	vpcmpeqd k1, xmm0, xmm1
	kortestb k1, k1 ; duplicate: ZF=0, CF=0
	jnz	.done
	vptestnmd k1, xmm0, xmm0 ; free slots
	kmovb edx, k1
	tzcnt edx, edx ; CF if no free slot
	jc .done
	mov [rax + rdx*4], r10d
.done:
	ret


bfs:
	mov r8, [queue]
	lea eax, [rdi + 1]
	mov [r8], eax
	mov dword [rsi + rdi*4], 1
	xor ecx, ecx ; head
	mov edx, 1 ; tail
.pop:
	mov eax, [r8 + rcx*4] ; ID + 1
	inc ecx
	mov r9d, [rsi + rax*4 - 4]
	inc r9d
	vpbroadcastd xmm3, r9d ; next level
	shl eax, 4
	vmovdqu xmm0, [rbp + rax - 16] ; neighbours (ID + 1, 0 = none)
	vptestmd k1, xmm0, xmm0
	kmovw k2, k1
	vpxor xmm2, xmm2, xmm2
	vpgatherdd xmm2{k2}, [rsi + xmm0*4 - 4]
	vptestnmd k2{k1}, xmm2, xmm2 ; wired and unvisited
	kmovw k3, k2
	vpscatterdd [rsi + xmm0*4 - 4]{k3}, xmm3
	vpcompressd xmm4{k2}{z}, xmm0
	vmovdqu [r8 + rdx*4], xmm4
	kmovb eax, k2
	popcnt eax, eax
	add edx, eax
	cmp ecx, edx
	jb .pop
	mov eax, edx
	ret

section '.rodata' align 16

pairs_10_1	    db 8 dup (10, 1)
pairs_100_1	    dw 4 dup (100, 1)
pairs_10000_1	dw 4 dup (10000, 1)

default_path		db 'input.txt', 0
fmt_part1		    db 'Part 1: %u', 10, 0
fmt_read_failed		db "failed to read '%s': %s", 10, 0
fmt_fail		    db '%s: %s', 10, 0
fmt_fail_at		    db '%s: %s at byte %lu', 10, 0
msg_bad_id		    db 'expected a light ID (up to 7 digits, below the input size)', 0
msg_expected_dash	db "expected '-'", 0
msg_self_wire		db 'light is wired to itself', 0
msg_too_many_wires	db 'light has more than 4 wires', 0
msg_unexpected		db "expected ',' or end of line", 0
msg_out_of_memory	db 'out of memory', 0
msg_bad_corners		db 'expected exactly 4 corner lights (two wires each)', 0
msg_disconnected	db 'lights are not all connected', 0
msg_no_centre		db 'grid has no single middle light', 0

section '.bss' writeable

path		dq ?
file_data	dq ?
rows		dq ?
dist_a		dq ?
dist_b		dq ?
queue		dq ?
limit		dd ?

include 'part2.inc'
