Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep SailCall SailTarget SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu bv_modu
  bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr bv_or bv_and bv_xor
  bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat bv_add_Z bv_sub_Z bv_mul_Z
  bool_to_bv bv_to_bits.

Require Import SailLegal.
Definition mark_writes := cons (Name SEE) (cons (Name R1) nil).

Lemma mark_safe pc rs :
  permitted (reset rs) (__DecodeA64 pc (at_body 6)) mark_writes /\
  permitted (reset rs) (__DecodeA64 pc (at_body 4)) mark_writes.
Proof.
  rewrite set_one,set_zero. unfold status,reset,mark_writes. split; permit.
Qed.

Definition follows {A} rs (m:Mon A) ws : Prop :=
  match m with
  | Interface.Next (Interface.RegRead r _) k =>
      exact_writes rs (k (register_lookup r rs)) ws
  | Interface.Next (Interface.RegWrite r _ v) k =>
      exists rest, exact_writes (register_set r v rs) (k tt) rest
  | Interface.Next (Interface.Choose ty) k =>
      forall v, exact_writes rs (k v) ws
  | Interface.Next _ _ => False
  | _ => True end.
Lemma invert_exact A rs (m:Mon A) ws :
  exact_writes rs m ws -> follows rs m ws.
Proof. intro H. destruct H;cbn [follows];eauto. Qed.

Ltac peel H :=
  sx_cbn_in H;
  match type of H with
  | exact_writes ?rs ?m ?ws =>
    let m' := eval hnf in m in
    change (exact_writes rs m' ws) in H;
    apply invert_exact in H; cbn beta iota delta [follows] in H
  end.

Theorem bad_choice pc rs :
  ~ exact_writes (reset rs) (__DecodeA64 pc (at_body 6)) mark_writes.
Proof.
  rewrite set_zero. unfold reset. intro H.
  peel H. peel H. destruct H as [ws H].
  peel H. specialize (H 3). peel H. exact H.
Qed.
Print Assumptions bad_choice.
Print Assumptions mark_safe.
