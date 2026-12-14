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
Require Application.
Require Import WrapperSelect SailSite SailCheckMark.
Require Import SuccessBranch OutputAllocate OutputCount.
Definition choose_success := fragment (strict (cons (Name SEE) nil)) (wrapper_word 20).
Definition reserve_buffer := fragment (ranged restore_writes) (wrapper_word 21).
Definition set_width := fragment (ranged (page_writes (Name R2))) (wrapper_word 22).
Definition chosen rs := pc_next (fallthrough (clear_branch rs)).
Definition reserved rs := pc_next (allocated (clear_branch rs)).
Definition counted_output rs := pc_next (set_OutputCount (clear_branch rs)).

Lemma choose_success_iff rs t :
  user_branch rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A48" ->
  register_lookup R1 rs = Ox"0000000000000000" ->
  (choose_success rs t <-> t = chosen rs).
Proof.
  intros U E P F. unfold choose_success.
  rewrite (fragment_step _ _ _ _ (fallthrough (clear_branch rs))).
  - unfold pc_after,chosen,fallthrough,reset,clear_branch. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply success_safe;unfold user_branch,clear_branch;simplify_regs;assumption.
  - intros pc s. apply success_step;unfold user_branch,clear_branch;simplify_regs;assumption.
  - unfold fallthrough,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions choose_success_iff.

Lemma reserve_buffer_iff rs t :
  sp0 rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A4C" ->
  (reserve_buffer rs t <-> t = reserved rs).
Proof.
  intros S E P. unfold reserve_buffer.
  rewrite (fragment_step _ _ _ _ (allocated (clear_branch rs))).
  - unfold pc_after,reserved,allocated,reset,clear_branch. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply allocate_safe. unfold sp0,clear_branch. simplify_regs. exact S.
  - intros pc s. apply allocate_step. unfold sp0,clear_branch. simplify_regs. exact S.
  - unfold allocated,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions reserve_buffer_iff.

Lemma set_width_iff rs t :
  register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A50" ->
  (set_width rs t <-> t = counted_output rs).
Proof.
  intros E P. unfold set_width.
  rewrite (fragment_step _ _ _ _ (set_OutputCount (clear_branch rs))).
  - unfold pc_after,counted_output,set_OutputCount,reset,clear_branch. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply safe_OutputCount.
  - intros pc s. apply step_OutputCount.
  - unfold set_OutputCount,reset,clear_branch. simplify_regs. exact E.
Qed.
Print Assumptions set_width_iff.
