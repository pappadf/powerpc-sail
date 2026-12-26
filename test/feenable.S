/* feenable.S — mtmsr and rfi that enable a pending floating-point exception.
 *
 * With FPSCR[FEX] already set and MSR[FE0] = MSR[FE1] = 0, an instruction
 * that sets FE0 or FE1 takes the floating-point enabled program exception at
 * once, with SRR0 at the instruction that would have executed next (MPC601UM
 * §5.4.7 and Figure 5-1; MPCFPE32B §6.4.7, Table 6-16).  See
 * fe_enable_exception in model/ppc_exceptions.sail.
 *
 *  1. FPSCR[ZE] and FPSCR[ZX] are set with mtfsb1 while FE is off, which
 *     makes FEX = 1 and takes nothing.
 *  2. mtmsr sets FE0.  The handler records SRR0 (the address after the
 *     mtmsr, label after_mtmsr) and SRR1 in r20/r21.
 *  3. rfi to after_rfi with SRR1 carrying FE1.  The exception is taken
 *     again, SRR0 = after_rfi; the handler records r22/r23 and halts.
 *
 * SRR1[11] (FP enabled) is set in both; SRR1[15] is clear on the 601 and set
 * on the later cores.  r24 counts handler entries (2).  r25 must stay 0:
 * nothing at after_mtmsr or after_rfi runs.
 */

#include "testlib.h"

	.text
	.globl _start
_start:
	li	24, 0
	li	25, 0

	/* --- the handler: "ba handler" at the program exception vector ---- */
	lis	9, 0xFFF0
	ori	9, 9, 0x0700
	lis	10, 0x4800
	ori	10, 10, (handler + 2)@l	/* ba handler (AA = 1)            */
	stw	10, 0(9)

	/* --- FEX = 1 with FE off ----------------------------------------- */
	mfmsr	4
	ori	4, 4, 0x2000		/* MSR[FP]                          */
	mtmsr	4
	mtfsb1	27			/* ZE                               */
	mtfsb1	5			/* ZX: an enabled exception, FEX = 1 */
	mffs	1

	/* --- case 1: mtmsr enables FE0 ----------------------------------- */
	ori	5, 4, 0x0800		/* MSR[FE0]                         */
	mtmsr	5
after_mtmsr:
	li	25, 0x11		/* must not execute                 */

	/* --- case 2: rfi enables FE1 ------------------------------------- */
case2:
	lis	6, after_rfi@h
	ori	6, 6, after_rfi@l
	mtspr	26, 6			/* SRR0                             */
	ori	7, 4, 0x0100		/* MSR[FE1]                         */
	mtspr	27, 7			/* SRR1                             */
	rfi
after_rfi:
	li	25, 0x22		/* must not execute                 */
	HALT(1)

handler:
	addi	24, 24, 1
	cmpwi	24, 1
	bne	second
	mfspr	20, 26
	mfspr	21, 27
	b	case2
second:
	mfspr	22, 26
	mfspr	23, 27
	HALT(0x2A)
