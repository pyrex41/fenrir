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

Require Import FormatReady FormatByte Segment SegmentBind SiteWalk SailReporter
  OutputDigit OutputFrame FrameBytes.

Theorem prepared_update initial ram rs u j :
  ready_at rs -> register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup _PC rs = Ox"0000000000102A54" ->
  uint (register_lookup R0 rs) = u / 2^Z.of_nat j ->
  (j < 64)%nat -> uint (register_lookup R2 rs) = Z.of_nat (64-j) ->
  uint (sp rs) + 64 <= 2^64 ->
  written_suffix initial ram (uint (sp rs)) 64 u j ->
  progresses regstate prepare_character
    (fun t => fetched t (wrapper_word 26) /\
      written_suffix initial
        (replace_byte ram (uint (add_vec (sp t) (register_lookup R2 t)))
          (uint (output_octet (register_lookup R3 t))))
        (uint (sp rs)) 64 u (S j)) rs.
Proof.
  intros R E P Q L N Bound Frame.
  eapply segment_map;[exact (character_ready rs u j R E P Q L N)|].
  intros t (Digit&Index&_&_&Stack&_&_&Fetch).
  split;[exact Fetch|]. rewrite <- Stack in Bound,Frame |- *.
  exact (output_update initial ram t u j L Bound Index Digit Frame).
Qed.
Print Assumptions prepared_update.
