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
Require Import DecimalWords DecimalFetch DecimalAscii.

(* STRB W1,[X5,#-1]! is shared by the digit and minus sign paths. *)
Definition store_byte_pre :=
  decode_strb_imm_aarch64_instrs_memory_single_general_immediate_signed_pre_idx
    ('b"00001") ('b"00101") ('b"111111111") ('b"00") ('b"00").

Lemma store_word pc :
  __DecodeA64 pc (decimal_word 30) = SEE_guard 650 store_byte_pre.
Proof. replace (decimal_word 30) with (Ox"381FFCA1" : mword 32) by reflexivity. chain. Qed.

Lemma store_fetch rs :
  register_lookup _PC rs = Ox"0000000000102A70" \/
  register_lookup _PC rs = Ox"0000000000102A84" ->
  decimal_fetch rs (decimal_word 30) /\
  __DecodeA64 (uint (register_lookup _PC rs)) (decimal_word 30) =
    SEE_guard 650 store_byte_pre.
Proof.
  intro P. split; [|apply store_word].
  unfold decimal_fetch. destruct P as [P|P]; rewrite P; vm_compute; reflexivity.
Qed.

Theorem digit_before_store rs :
  register_lookup _PC rs = Ox"0000000000102A64" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  register_lookup R4 rs = Ox"000000000000000A" ->
  (exists last, digit_ascii rs last) /\
  forall last, digit_ascii rs last ->
    let u := uint (register_lookup R2 rs) in
    decimal_fetch last (decimal_word 30) /\
    uint (register_lookup R3 last) = u / 10 /\
    uint (register_lookup R1 last) = 48 + u mod 10 /\
    48 <= uint (register_lookup R1 last) <= 57.
Proof.
  intros P E T. destruct (digit_ascii_exact rs P E T) as (Run&All).
  split; [exact Run|]. intros last H u.
  destruct (All last H) as (PC&Q&D).
  split; [exact (proj1 (store_fetch last (or_introl PC)))|].
  split; [exact Q|]. rewrite D. fold u.
  pose proof (Z.div_mod u 10 ltac:(lia)).
  pose proof (Z.mod_pos_bound u 10 ltac:(lia)). lia.
Qed.
Print Assumptions digit_before_store.
