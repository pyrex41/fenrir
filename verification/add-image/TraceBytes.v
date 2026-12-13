(* Combine word theorems at the continuation of each decoded reporter
   instruction. Runs require actual translation witnesses. *)
Require Import Link Image Application FrameBytes SailBacking.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmAdds BuriArm.BuriArmPC.
Require Import SailNext SailRetry SailCall SailTrap SailReporter SailSpill SailTransfer
  SailStage SailAccess SailDescriptor SailReadOnly SailPrefix SailSingle SailFirst
  SailIssue SailStackRequests SailStore SailCommit SailTranslate SailReceive SailReply SailWordStep.
Import Defs.
Open Scope Z.
Require Import SailActions.
Require Import SailPosted SailFinish SailIssued SailSaveStage SailRam.

Require Import SailOpening SailPostState SailSequential.
Require Import TotalEffects.
Fixpoint replay_bytes es (ram:memory) :=
  match es with
  | nil => ram
  | cons (Changed _) rest => replay_bytes rest ram
  | cons (Stored _ pa v) rest => replay_bytes rest (store 8 ram (uint pa) (uint v))
  end.

Definition outside q e :=
  match e with
  | Changed _ => True
  | Stored _ pa _ => q < uint pa \/ uint pa + 8 <= q
  end.

Theorem total_bytes A l mapping d s out y rs ram (m:Mon A) es :
  total l mapping d s out y rs ram m es -> out = replay_bytes es ram.
Proof.
  intro H. induction H; try assumption; try reflexivity.
  - match goal with E:ex _ |- _ => destruct E as [v V] end. eauto.
  - cbn [replay_bytes]. match goal with IH:forall _, out = _ |- _ => exact (IH None) end.
Qed.

Theorem untouched es ram q :
  List.Forall (outside q) es -> replay_bytes es ram q = ram q.
Proof.
  revert ram. induction es as [|e es IH];intros ram H;[reflexivity|].
  inversion H; subst. destruct e; cbn [replay_bytes]; rewrite IH by assumption.
  - reflexivity.
  - apply unchanged. assumption.
Qed.
Print Assumptions total_bytes.
Print Assumptions untouched.

Corollary total_frame A l mapping d s out y rs ram (m:Mon A) es q :
  total l mapping d s out y rs ram m es ->
  List.Forall (outside q) es -> out q = ram q.
Proof.
  intros T U. rewrite (total_bytes _ _ _ _ _ _ _ _ _ _ _ T).
  exact (untouched _ _ _ U).
Qed.

Corollary reject_changed_byte A l mapping d s out y rs ram (m:Mon A) es q :
  List.Forall (outside q) es -> out q <> ram q ->
  ~ total l mapping d s out y rs ram m es.
Proof. intros U N T. apply N. eapply total_frame; eassumption. Qed.
Print Assumptions total_frame.
Print Assumptions reject_changed_byte.
