(* Overflow status one through the common caller restore and quiet exit. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep BuriArm.BuriArmAdds SailCall SailArithmetic SailTarget SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu bv_modu
  bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr bv_or bv_and bv_xor
  bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat bv_add_Z bv_sub_Z bv_mul_Z
  bool_to_bv bv_to_bits.
Require Import SailLegal SailReturnPath.
Require Import BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.
Require Import Link CheckedAdd AddFlag DecimalDigits DecimalOne DecimalReturn
  FrameBytes CallerRead SailReporter RuntimeReturn ResultFrame Segment SegmentBind
  SiteReady SiteWalk ClearValue DecimalQuietWrapper.

Definition decimal_failure_exit ram := quiet_wrapper (Ox"0000000000000001") ram.

Lemma decimal_failure_release ram rs :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = resume_pc Location ->
  sp rs = caller_slot ->
  load 8 ram (uint caller_slot) = uint runtime_link ->
  progresses regstate (cons decimal_one_instr nil) (decimal_failure_exit ram) rs.
Proof.
  intros R E P S Link.
  eapply segment_step;[intro t;exact (decimal_one_loaded rs t P E)|].
  apply quiet_wrapper_ready.
  - unfold decimal_one_next,pc_next,decimal_one_state,reset,clear_branch.
    preserve_ready. exact R.
  - unfold decimal_one_next,pc_next,decimal_one_state,reset,clear_branch. simplify_regs. exact E.
  - unfold decimal_one_next,pc_next,decimal_one_state,reset,clear_branch,sp. simplify_regs. exact S.
  - unfold decimal_one_next,pc_next,decimal_one_state,reset,clear_branch. simplify_regs. rewrite P. reflexivity.
  - unfold decimal_one_next,pc_next,decimal_one_state,reset,clear_branch. simplify_regs. reflexivity.
  - exact Link.
  - right. reflexivity.
Qed.
Print Assumptions decimal_failure_release.
