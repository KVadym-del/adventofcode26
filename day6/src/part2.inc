P2_ID1    = 1
P2_X1     = 47
P2_Y1     = 30
P2_ID2    = 2
P2_X2     = 29
P2_Y2     = 59
P2_ID3    = 3
P2_X3     = 56
P2_Y3     = 35
P2_TARGET = 2026

macro solve_axis a, b, u, v
{
	imul rax, rbp, a
	imul r10, r15, b
	sub rax, r10
	cqo
	idiv r11
	test rdx, rdx
	jnz .bad_placement
	mov u, rax
	imul rax, r14, b
	imul r10, rbx, a
	sub rax, r10
	cqo
	idiv r11
	test rdx, rdx
	jnz .bad_placement
	mov v, rax
}

section '.text' executable

part2:
	push rbx
	push rbp
	push r12
	push r13
	push r14
	push r15

	mov eax, P2_ID1
	call grid_position
	jc .missing
	mov r12d, r8d ; r1
	mov r13d, r9d ; c1
	mov eax, P2_ID2
	call grid_position
	jc .missing
	sub r8, r12
	sub r9, r13
	mov r14, r8 ; dr2
	mov r15, r9 ; dc2
	mov eax, P2_ID3
	call grid_position
	jc .missing
	sub r8, r12
	sub r9, r13
	mov rbx, r8 ; dr3
	mov rbp, r9 ; dc3
	mov eax, P2_TARGET
	call grid_position
	jc .missing
	sub r8, r12
	sub r9, r13
	mov r12, r8 ; drT
	mov r13, r9 ; dcT

	; D = dr2*dc3 - dc2*dr3
	mov r11, r14
	imul r11, rbp
	mov rax, r15
	imul rax, rbx
	sub r11, rax
	jz .bad_placement

	solve_axis P2_X2 - P2_X1, P2_X3 - P2_X1, rdi, rsi ; ux, vx
	solve_axis P2_Y2 - P2_Y1, P2_Y3 - P2_Y1, r8, r9   ; uy, vy

	; u and v must be perpendicular, equally long and non-zero
	mov rax, rdi
	imul rax, rsi
	mov r10, r8
	imul r10, r9
	add rax, r10 ; u.v
	jnz .bad_placement
	mov rax, rdi
	imul rax, rdi
	mov r10, r8
	imul r10, r8
	add rax, r10 ; |u|^2
	jz .bad_placement
	mov r10, rsi
	imul r10, rsi
	mov rcx, r9
	imul rcx, r9
	add r10, rcx ; |v|^2
	cmp rax, r10
	jne .bad_placement

	; P1 + drT*u + dcT*v
	imul rdi, r12
	imul rsi, r13
	lea rax, [rdi + rsi + P2_X1]
	imul r8, r12
	imul r9, r13
	lea rdx, [r8 + r9 + P2_Y1]
	clc
.return:
	pop r15
	pop r14
	pop r13
	pop r12
	pop rbp
	pop rbx
	ret
.missing:
	lea rcx, [msg_p2_missing]
	stc
	jmp .return
.bad_placement:
	lea rcx, [msg_p2_placement]
	stc
	jmp .return

grid_position:
	cmp eax, ecx
	jae .missing
	mov r8d, [rdi + rax*4] ; dA + 1
	test r8d, r8d
	jz .missing
	mov r9d, [rsi + rax*4] ; dB + 1
	lea r10d, [r8 + r9]
	sub r10d, edx
	dec r10d
	sar r10d, 1 ; r = (dA + dB - (n-1)) / 2
	sub r8d, r9d
	lea r9d, [r8 + rdx - 1]
	sar r9d, 1 ; c = (dA - dB + (n-1)) / 2
	mov r8d, r10d
	clc
	ret
.missing:
	stc
	ret

section '.rodata'

fmt_part2         db 'Part 2: %ld,%ld', 10, 0
msg_p2_missing    db 'part 2: light 1, 2, 3 or the target is not in the grid', 0
msg_p2_placement  db 'part 2: lights 1, 2, 3 cannot be placed on a square grid', 0
