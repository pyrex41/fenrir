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

Require Import SailLegal SailReadOnly SailDescriptor SailWitness.
Require Import SailLabels SailPrefix.
Require Import SailWidth.

(* Inspect the real initializer, consuming only register writes. No
   claim about the state after the remaining initialization work. *)
Fixpoint after_writes (n:nat) (m:Mon unit) : option (Mon unit) :=
  match n with
  | O => Some m
  | S i =>
    match m with
    | Interface.Next oc k =>
      match oc in @Interface.outcome _ T return (T -> Mon unit) -> option (Mon unit) with
      | Interface.RegWrite _ _ _ => fun f => after_writes i (f tt)
      | _ => fun _ => None
      end k
    | _ => None
    end
  end.

Lemma initial_width_write :
  exists k, after_writes 303 (sail_model_init tt) =
    Some (Interface.Next (Interface.RegWrite __supported_pa_size None 56) k).
Proof. eexists. reflexivity. Qed.

Definition with_width rs := register_set __supported_pa_size 56 rs.

Lemma initialized_width rs :
  reads (with_width rs) (fun n => n = 56) (AArch64_PAMax tt).
Proof. apply width_56. unfold width,with_width. now rewrite register_lookup_set. Qed.
Print Assumptions initial_width_write.
Print Assumptions initialized_width.
