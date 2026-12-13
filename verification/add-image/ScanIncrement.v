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
Require Import ScanWords.
From Coq Require Import Lia.

(* Count every byte, including the terminating zero. *)
Definition bumped rs :=
  register_set R1 (adds_sum (register_lookup R1 rs) (Ox"0000000000000001"))
    (register_set SEE 18 (reset rs)).

Lemma bump_step pc rs s :
  sexec (reset rs) (__DecodeA64 pc (wrapper_word 42)) s tt <-> s = bumped rs.
Proof.
  rewrite scan_increment. unfold addi,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. unfold bumped,reset.
    simplify_regs. rewrite ?subrange_full_64, ?zero_extend_64. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|].
    unfold bumped,reset. simplify_regs. rewrite ?subrange_full_64, ?zero_extend_64. reflexivity.
Qed.

Lemma bump_safe pc rs :
  exact_writes (reset rs) (__DecodeA64 pc (wrapper_word 42)) (page_writes (Name R1)).
Proof. rewrite scan_increment. unfold addi,reset,page_writes. repeat check_write. Qed.

Definition bump rs last :=
  fragment (strict (page_writes (Name R1))) (wrapper_word 42) rs last.

Lemma bump_iff rs last :
  register_lookup _PC rs = Ox"0000000000102AA0" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (bump rs last <-> last = pc_next (bumped (clear_branch rs))).
Proof.
  intros P E. unfold bump.
  rewrite (fragment_step _ _ _ _ (bumped (clear_branch rs))).
  - unfold pc_after,bumped,reset,clear_branch. simplify_regs. reflexivity.
  - unfold fetched. rewrite P. vm_compute. reflexivity.
  - intro pc. apply bump_safe.
  - intros pc t. apply bump_step.
  - unfold bumped,reset,clear_branch. simplify_regs. exact E.
Qed.

Lemma bump_count rs i :
  uint (register_lookup R1 rs) = Z.of_nat i -> Z.of_nat i + 1 < 2^64 ->
  uint (register_lookup R1 (pc_next (bumped (clear_branch rs)))) = Z.of_nat (S i).
Proof.
  intros I B. unfold pc_next,bumped,clear_branch. simplify_regs.
  rewrite chez_0014_sum,I. change (uint (Ox"0000000000000001")) with 1.
  rewrite Z.mod_small;lia.
Qed.
Print Assumptions bump_step.
Print Assumptions bump_safe.
Print Assumptions bump_iff.
Print Assumptions bump_count.
