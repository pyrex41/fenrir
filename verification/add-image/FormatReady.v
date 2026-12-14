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

Require Import FormatPath FormatIndex Segment SegmentBind SiteWalk SiteReady SailReporter
  CountMath OutputDigit OutputFrame FrameBytes.

Definition index_op := fragment (ranged (page_writes (Name R2))) (wrapper_word 25).
Definition prepare_character := (character_path ++ [index_op])%list.

Theorem character_ready rs u j :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A54" ->
  uint (register_lookup R0 rs) = u / 2^Z.of_nat j ->
  (j < 64)%nat -> uint (register_lookup R2 rs) = Z.of_nat (64-j) ->
  progresses regstate prepare_character
    (fun t => uint (register_lookup R3 t) = output_digit u j /\
      uint (register_lookup R2 t) = Z.of_nat (64-S j) /\
      ready_at t /\ register_lookup __ThisInstrEnc t = __A64 /\
      sp t = sp rs /\ register_lookup R0 t = register_lookup R0 rs /\
      register_lookup _PC t = Ox"0000000000102A60" /\ fetched t (wrapper_word 26)) rs.
Proof.
  intros R E P Q L N. unfold prepare_character.
  eapply segment_bind;[exact (compiled_character rs u j R E P Q)|].
  intros t (Digit&Ready&Enc&Stack&Index&Value&PC&Fetch).
  eapply segment_step with (result:=pc_next (indexed (clear_branch t))).
  - intro v. unfold index_op.
    rewrite (fragment_step _ _ _ _ (indexed (clear_branch t))).
    + unfold pc_after,indexed,reset,clear_branch. simplify_regs. reflexivity.
    + exact Fetch.
    + intro pc. apply index_safe.
    + intros pc s. apply index_step.
    + unfold indexed,reset,clear_branch. simplify_regs. exact Enc.
  - cbn [progresses]. unfold pc_next,indexed,reset,clear_branch.
    split;[simplify_regs;exact Digit|]. split.
    + simplify_regs. rewrite Index,decrement_value by lia. lia.
    + split;[preserve_ready;exact Ready|]. unfold sp,fetched. simplify_regs. rewrite PC.
      split;[exact Enc|]. split;[exact Stack|]. split;[exact Value|].
      split;[reflexivity|vm_compute;reflexivity].
Qed.
Print Assumptions character_ready.
