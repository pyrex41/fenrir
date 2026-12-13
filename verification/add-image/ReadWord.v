(* The actual stack instructions in the compiled checked-add reporter.
   Stop at the first single-word access, retaining the second word
   and the architectural writeback as executable continuations. *)
Require Import Link CheckedAdd AddFlag Image Application.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmPC.
Require Import SailStep SailTarget SailNext SailRetry SailOpening SailFetch
  SailReturnPath SailSuccess SailInvoke SailTrap SailRoute SailOverflow SailSite
  SailConfig SailSpill SailLocation SailLinkReturn SailResume SailJoin SailProgram
  SailReporter SailWitness SailReadOnly SailStack SailAlign SailProfile SailHandler.
Import Defs.
Open Scope Z.
Require Import BuriArm.BuriArmDecode SailCall SailTransfer SailStackPath SailAccess SailLabels SailGpr SailStage SailIssue.
Require Import BuriArm.BuriArmSeq BuriArm.BuriArmAdds SailSingle SailDescriptor SailPrefix.
Require Import SailFirst SailStackRequests SailIssued SailFirstStage SailBeginTranslation SailWordStep
  SailActions SailFinish SailReply SailCommit SailFields SailLayout SailTranslate.
Require Import SailRegime SailWidth SailInitWidth SailEntryWidth SailWidthCase
  SailSaveStage SailArithmetic FrameBytes.
Require Import SailCandidate SailWalkRequest.
Require Import SailWalkSave SailBoundaries SailRam SailParameters SailStageOne SailBlankAddress.
Require Import TagIdentity SailAlignmentCheck.

Require Import SailPosted.
Require Import CheckedOutput.
Require Import FullAddressProof SailContext.
Require Import TranslateChecked ReadStep SailReceive.

Definition readable_identity p :=
  forall a, good_address p a -> readable (fun q => q) p a.

Definition loaded_word rs ram p d (v:mword 64) s (m:Mon (mword 64)) :=
  s = clear_guard rs /\ exists a, good_address p a /\
  read_step ram (fun q => q) p a d v
    (fun t rest => stage (fun u z => u = s /\ z = returnM v) t rest nil) s m.

Lemma read_word rs ram p d (v:mword 64) :
  plain rs -> quiet (clear_guard rs) -> IsAligned__1 p 8 = true ->
  walk_for MemOp_LOAD rs p d -> readable_identity p ->
  reads (clear_guard rs) (clean_fault d) (AArch64_CheckDebug p d 8) ->
  reads (clear_guard rs) (fun b => b = false) (BigEndian AccessType_GPR) ->
  load 8 ram (uint p) = uint v ->
  stage (loaded_word rs ram p d v) rs (single_read p d)
    (cons (Name InGuardedPage) nil).
Proof.
  intros P Q B Walk I Debug Endian Bytes.
  unfold single_read.
  eapply stage_sequence with (before:=nil) (after:=cons (Name InGuardedPage) nil);
    [exact (read_translation _ _ d P B)|].
  intros t rest (->&R). destruct R as [k K].
  assert (S:stage (fun s m => s = clear_guard rs /\ exists a, good_address p a /\ m = k a)
    rs (AArch64_TranslateAddress p d true 8 >>= k) (cons (Name InGuardedPage) nil)).
  { eapply stage_sequence with (before:=cons (Name InGuardedPage) nil) (after:=nil);
      [exact (translate_checked _ _ _ Walk Debug)|].
    intros s rest (->&a&H&->). apply Stop. split;[reflexivity|]. exists a. now split. }
  eapply stage_sequence with (before:=cons (Name InGuardedPage) nil) (after:=nil);[exact S|].
  intros s m (->&a&H&->).
  eapply stage_tail;[exact (K _ _ Q (proj1 H))|].
  split;[reflexivity|]. exists a. split;[exact H|].
  apply read_continue;[apply read_event;exact (proj2 (I a H))|exact (I a H)|exact Bytes|].
  eapply stage_bind;[exact Endian|]. intros b ->. apply Stop. now split.
Qed.
Print Assumptions read_word.

Require Import CheckedWitness.
Lemma sample_readable x y :
  let p := down (frame (sample_layout x y)) in
  readable_identity (low_at p) /\ readable_identity (high_at p).
Proof.
  destruct (sample_identity x y) as (Lo&Hi).
  split; intros a (N&V&P); split.
  all: try (split;[exact N|];split;[exact V|];unfold ordinary_ram;rewrite P;assumption).
  all: unfold data_ram,ordinary_ram;rewrite P;split;vm_compute;reflexivity.
Qed.
Print Assumptions sample_readable.

Require Import SailSize.
Lemma spill_walks x y rs op d :
  route_ready rs -> width rs = 56 ->
  register_lookup FeatureImpl rs = register_lookup FeatureImpl core ->
  plain_gpr op d ->
  let p := down (frame (sample_layout x y)) in
  walk_for op rs (low_at p) d /\ walk_for op rs (high_at p) d.
Proof.
  intros Route W F D p.
  destruct (two_views x y) as (L&_).
  pose proof Route as (U&Labels&T&_).
  destruct (spill_parameters rs _ _ _ (AccessDescriptor_ss d) L
    ltac:(vm_compute;discriminate) ltac:(vm_compute;discriminate) T F U Labels)
    as (Low&High).
  split.
  - split;[exact Low|]. split;[exact Route|]. split;[exact W|]. split;[exact D|].
    split;[exact (proj1 (sample_stable x y))|].
    intros b k z. exact (proj1 (sample_size x y b k z)).
  - split;[exact High|]. split;[exact Route|]. split;[exact W|]. split;[exact D|].
    split;[exact (proj2 (sample_stable x y))|].
    intros b k z. exact (proj2 (sample_size x y b k z)).
Qed.
Print Assumptions spill_walks.
