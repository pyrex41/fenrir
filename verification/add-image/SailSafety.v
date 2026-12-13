(* A universal totality judgment on the actual Sail event tree. No rule for
   memory, exceptions, system calls, discard, failure or an unapproved write. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailDecode SailStep SailChoice SailTarget.
Import Defs.
From stdpp.bitvector Require Import definitions tactics.
(* stdpp marks its bitvector operations Opaque (for its own automation).
   Making them transparent in this file lets head reduction evaluate the
   model's closed bit comparisons; it changes no definition. *)
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu bv_modu
  bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr bv_or bv_and bv_xor
  bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat bv_add_Z bv_sub_Z bv_mul_Z
  bool_to_bv bv_to_bits.
Open Scope Z.

Definition allowed {T} (r:register T) : bool :=
  match r with
  | SEE | PSTATE | R0 | Branchtypetaken | __BranchTaken | _PC => true
  | _ => false
  end.

Inductive safe {A} : regstate -> Mon A -> Prop :=
| Ended rs a : safe rs (Interface.Ret a)
| Seen rs T (r : register T) ak k :
    safe rs (k (register_lookup r rs)) ->
    safe rs (Interface.Next (Interface.RegRead r ak) k)
| Wrote rs T (r : register T) ak (x:T) k :
    allowed r = true ->
    safe (register_set r x rs) (k tt) ->
    safe rs (Interface.Next (Interface.RegWrite r ak x) k)
| Every rs ty k :
    (forall v:choose_type ty, safe rs (k v)) ->
    safe rs (Interface.Next (Interface.Choose ty) k).

Theorem safe_progress A rs (m:Mon A) :
  safe rs m -> exists rs' v, sexec rs m rs' v.
Proof.
  intro H. induction H as [rs a|rs T r ak k S [s [v E]]|
                         rs T r ak x k W S [s [v E]]|rs ty k S IH].
  - eexists. eexists. constructor.
  - exists s,v. now apply SRead.
  - exists s,v. now apply SWrite.
  - assert (i:choose_type ty) by (cbv [choose_type]; exact inhabitant).
    destruct (IH i) as (s & v & E). exists s,v. eapply SChoose;exact E.
Qed.

Ltac safe_step :=
  sx_cbn; sx_rw; sx_cbn;
  match goal with
  | |- safe ?rs ?m =>
      let m' := eval hnf in m in change (safe rs m');
      first [ apply Ended | apply Seen | apply Wrote; [reflexivity|] | apply Every; intro ]
  end.

Ltac discharge := repeat safe_step.

Lemma add_safe pc rs :
  Z.ltb (register_lookup SEE rs) 15 = true ->
  safe rs (__DecodeA64 pc fen_word).
Proof.
  intro H. rewrite fenrir_decode, fenrir_execute. unfold adds_x0_x1_x0. discharge.
Qed.

Lemma dir_safe b rs :
  user_branch rs -> register_lookup _PC rs = Ox"0000000000102AD8" ->
  safe rs (dir b).
Proof.
  intros (HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI) PC.
  destruct b; cbn [dir]; discharge.
Qed.
Print Assumptions safe_progress.
Print Assumptions add_safe.
Print Assumptions dir_safe.
