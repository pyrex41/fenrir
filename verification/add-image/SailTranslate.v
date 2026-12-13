(* Separate the arithmetic reporter's actual address translation call
   from its continuation. No success or identity mapping is stipulated. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq.
Require Import SailReadOnly SailPrefix SailStage SailDescriptor SailSingle SailPosted.
Import Defs.
Open Scope Z.

Definition plain rs :=
  vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_LSE2) = false /\
  vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_MTE2) = false.
Definition quiet rs :=
  vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_TME) = false /\
  vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_MTE2) = false /\
  register_lookup SPESampleInFlight rs = false.

Inductive translates p d v : Mon unit -> Prop :=
| Translate k :
    (forall a rs, quiet rs -> IsFault a = false ->
       reaches rs (deliver a d v) (k a)) ->
    translates p d v (AArch64_TranslateAddress p d true 8 >>= k).

Lemma any_status rs : reads rs (fun _ => True) (undefined_PhysMemRetStatus tt).
Proof.
  unfold undefined_PhysMemRetStatus,undefined_Fault,undefined_ErrorState.
  repeat discard_field. apply Returns. exact I.
Qed.

Lemma write_translation rs p d v :
  plain rs -> IsAligned__1 p 8 = true ->
  stage (fun t m => t = rs /\ translates p d v m) rs (single_write p d v) nil.
Proof.
  intros (L&M) A. unfold single_write,AArch64_MemSingle_set__1.
  apply Inspect. rewrite L. cbv iota beta zeta. rewrite A.
  apply Inspect. rewrite M.
  apply Stop. split; [reflexivity|]. apply Translate.
  intros a t (T&Tag&S) F.
  rewrite F. apply Consult. rewrite T. apply Consult. rewrite Tag.
  apply Consult. rewrite S.
  eapply reaches_bind; [apply any_status|]. intros ? _.
  eapply reaches_bind; [apply undef_flag|]. intros ? _.
  (* For an aligned, unpaired word all three atomicity cases agree. *)
  match goal with
  | |- reaches _ _ ((if ?c then _ else _) >>= _) => destruct c
  end; [apply Here|].
  match goal with
  | |- reaches _ _ ((if ?c then _ else _) >>= _) => destruct c
  end; apply Here.
Qed.
Print Assumptions any_status.
Print Assumptions write_translation.
