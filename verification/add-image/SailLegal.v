(* The choice environment must return an element of the Sail choice domain.
   Prove that domain inhabited at every choice. Keep the unrestricted
   judgment for the instructions already proved with it. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq.
Require Import SailCall SailOpening.
From Coq Require Import Lia.
Import Defs.
Open Scope Z.

Inductive permitted {A} : regstate -> Mon A -> list reg_name -> Prop :=
| Done rs a : permitted rs (Interface.Ret a) nil
| Get rs T (r:register T) ak k ws :
    permitted rs (k (register_lookup r rs)) ws ->
    permitted rs (Interface.Next (Interface.RegRead r ak) k) ws
| Put rs T (r:register T) ak v k ws :
    permitted (register_set r v rs) (k tt) ws ->
    permitted rs (Interface.Next (Interface.RegWrite r ak v) k) (cons (Name r) ws)
| Pick rs ty k ws :
    (exists v, choose_prop ty v) ->
    (forall v, choose_prop ty v -> permitted rs (k v) ws) ->
    permitted rs (Interface.Next (Interface.Choose ty) k) ws.

Lemma permitted_progress A rs (m:Mon A) ws :
  permitted rs m ws -> exists s a, sexec rs m s a.
Proof.
  intro H. induction H as [rs a|rs T r ak k ws S [s [a E]]|
                          rs T r ak v k ws S [s [a E]]|rs ty k ws [v V] S IH].
  - exists rs,a. constructor.
  - exists s,a. now apply SRead.
  - exists s,a. now apply SWrite.
  - destruct (IH v V) as (s&a&E). exists s,a. eapply SChoose;exact E.
Qed.

Lemma valid_pick T (xs:list T) i :
  choose_prop (ChooseRange 0 (Z.of_nat (List.length xs)-1)) i ->
  exists v, List.nth_error xs (Z.to_nat i) = Some v.
Proof.
  cbn [choose_prop choose_type]. intro I.
  assert (B : (Z.to_nat i < List.length xs)%nat) by lia.
  apply List.nth_error_Some in B. destruct (List.nth_error _ _); [eauto|contradiction].
Qed.

Ltac permitted_step :=
  sx_cbn; sx_rw; sx_cbn;
  match goal with
  | |- permitted ?rs ?m ?ws =>
      let m' := eval hnf in m in change (permitted rs m' ws);
      first [apply Done | apply Get | apply Put |
        apply Pick; [first [exists 0; vm_compute;split;congruence |
                            exists inhabitant;exact I] | intros ? ?]]
  end.

Ltac valid_index :=
  sx_cbn; sx_rw; sx_cbn;
  match goal with
  | |- permitted _ ?m _ =>
    let x := sx_head m in
    lazymatch x with
    | List.nth_error ?xs (Z.to_nat ?i) =>
      let H := fresh in let E := fresh in
      assert (H : choose_prop (ChooseRange 0 (Z.of_nat (List.length xs)-1)) i) by assumption;
      destruct (valid_pick _ xs i H) as [? E]; rewrite E
    end
  end.
Ltac permit := repeat first [permitted_step | valid_index].

Lemma invalid_reply : ~ choose_prop (ChooseRange 0 2) 3.
Proof. cbn [choose_prop]. lia. Qed.

Print Assumptions permitted_progress.
Print Assumptions valid_pick.
Print Assumptions invalid_reply.
