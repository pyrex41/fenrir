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

Require Import FormatStep FormatValue OutputDigit Segment SiteWalk SiteReady SailReporter.

Definition character_op i := fragment (ranged (page_writes (Name R3))) (wrapper_word i).
Definition character_path := [character_op 23;character_op 24]%list.

Theorem compiled_character rs u j :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A54" ->
  uint (register_lookup R0 rs) = u / 2^Z.of_nat j ->
  progresses regstate character_path
    (fun t => uint (register_lookup R3 t) = output_digit u j /\
      ready_at t /\ register_lookup __ThisInstrEnc t = __A64 /\
      sp t = sp rs /\ register_lookup R2 t = register_lookup R2 rs /\
      register_lookup R0 t = register_lookup R0 rs /\
      register_lookup _PC t = Ox"0000000000102A5C" /\ fetched t (wrapper_word 25)) rs.
Proof.
  intros R E P Q. unfold character_path.
  eapply segment_step with (result:=low_next rs).
  - intro t. unfold character_op,low_next.
    rewrite (fragment_step _ _ _ _ (low_state (clear_branch rs))).
    + unfold pc_after,low_state,reset,clear_branch. simplify_regs. reflexivity.
    + unfold fetched. rewrite P. vm_compute. reflexivity.
    + intro pc. apply low_safe.
    + intros pc s. apply low_step.
    + unfold low_state,reset,clear_branch. simplify_regs. exact E.
  - eapply segment_step with (result:=ascii_next (low_next rs)).
    + intro t. unfold character_op,ascii_next.
      rewrite (fragment_step _ _ _ _ (ascii_state (clear_branch (low_next rs)))).
      * unfold pc_after,ascii_state,reset,clear_branch. simplify_regs. reflexivity.
      * unfold fetched,low_next,pc_next,low_state,reset,clear_branch. simplify_regs. rewrite P. vm_compute. reflexivity.
      * intro pc. apply ascii_safe.
      * intros pc s. apply ascii_step.
      * unfold ascii_state,low_next,pc_next,low_state,reset,clear_branch. simplify_regs. exact E.
    + cbn [progresses]. split;[exact (ascii_position rs u j Q)|].
      unfold ascii_next,low_next,pc_next,ascii_state,low_state,reset,clear_branch.
      split;[preserve_ready;exact R|]. unfold sp,fetched. simplify_regs. rewrite P.
      split;[exact E|]. vm_compute. repeat split.
Qed.
Print Assumptions compiled_character.
