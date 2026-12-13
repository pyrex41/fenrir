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
Require Import TranslateChecked FullAddressProof SampleWalks SailGuardDelta
  SailPostState SailSequential SailBacking.
Require Import CleanCover SamplePair.
Require Import CleanModel.
Require Import RunningFields RunningProfile.
Require Import TotalEffects CheckedWitness.
Require Import TotalWord DerivedPair ReachedPair.
Require Import TotalPair PlainSave.
Require Import TotalSample TraceBytes.
Require Import SaveToSite SailRange SailWalkFull SailStore.
Require Import SiteWalk ReadWord Reload ReloadPair.
Lemma prepared_read rs ram p d (v:mword 64) :
  ready_at rs -> plain_gpr MemOp_LOAD d -> IsAligned__1 p 8 = true ->
  walk_for MemOp_LOAD rs p d -> readable_identity p -> load 8 ram (uint p) = uint v ->
  reload ram d (clear_guard rs) v rs (single_read p d) (read_trace p v).
Proof.
  intros R D B W I Bytes.
  destruct (ready_clear _ R) as (F&Route&Run&_).
  destruct (valid_fields _ F) as (_&_&Q&_&Endian&_).
  destruct (valid_fields _ (proj1 R)) as (_&P&_).
  apply reload_word,read_word;try assumption.
  exact (clean_for_all_addresses _ _ D (running_profile _ Route Run) p).
Qed.

Definition saved_code := Ox"0000000000000001".
Definition saved_link := Ox"0000000000102A48".

Theorem sample_reload x y rs ram d :
  let l := sample_layout x y in
  ready_at rs -> sp rs = down (frame l) -> plain_gpr MemOp_LOAD d ->
  load 8 ram (spill l) = 1 -> load 8 ram (spill l+8) = Image.caller ->
  let u := clear_guard (clear_guard rs) in
  reload ram d (popped u saved_code saved_link) tt rs (load_rest rs d)
    (List.app (pair_reads (sp rs) saved_code saved_link) restored_registers).
Proof.
  intros l R P D Lo Hi u.
  destruct (two_views x y) as (L&_). fold l in L.
  destruct (stack_checks _ _ _ L) as (_&_&_&A&B&_).
  destruct (pointers _ _ _ L) as (_&_&E&G&_).
  pose proof (ready_clear _ R) as T.
  destruct (valid_fields _ (proj1 T)) as (_&_&_&Access).
  destruct (valid_fields _ (proj1 (ready_clear _ T))) as (S&_&(_&_&Idle)&_).
  destruct (sample_readable x y) as (Left&Right).
  apply finish_reload;[apply can_load;[exact Access|rewrite P;exact B]|exact D|exact S|exact Idle| |].
  - rewrite P. apply prepared_read;[exact R|exact D|exact A| |exact Left|].
    + destruct R as (_&Route&_&W&F). exact (proj1 (spill_walks x y _ _ _ Route W F D)).
    + unfold low_at. rewrite word_unsigned,E,Lo. reflexivity.
  - rewrite P. apply prepared_read;[exact T|exact D|exact B| |exact Right|].
    + destruct T as (_&Route&_&W&F). exact (proj2 (spill_walks x y _ _ _ Route W F D)).
    + unfold high_at. rewrite word_unsigned,G,Hi. reflexivity.
Qed.
Print Assumptions prepared_read.
Print Assumptions sample_reload.
