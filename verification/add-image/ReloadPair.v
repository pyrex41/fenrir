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
Require Import ReadWord Reload SailOpening.
Definition pair_reads p x y := List.app (read_trace (low_at p) x) (read_trace (high_at p) y).
Definition restored_registers :=
  cons (RegisterChange (Name R1)) (cons (RegisterChange (Name R30))
    (cons (RegisterChange (Name SP_EL0)) nil)).

Lemma finish_reload rs ram d x y :
  let p := sp rs in let t := clear_guard rs in let u := clear_guard t in
  aligned_read t (high_at p) -> plain_gpr MemOp_LOAD d ->
  sp0 u -> register_lookup SPESampleInFlight u = false ->
  reload ram d t x rs (single_read (low_at p) d) (read_trace (low_at p) x) ->
  reload ram d u y t (single_read (high_at p) d) (read_trace (high_at p) y) ->
  reload ram d (popped u x y) tt rs (load_rest rs d)
    (List.app (pair_reads p x y) restored_registers).
Proof.
  intros p t u Al D S F Lo Hi.
  unfold load_rest,bind0.
  eapply reload_resume4 with (s:=u) (v:=(x,y)).
  - unfold pair_reads. eapply reload_bind;[exact Lo|].
    eapply reload_bind with (es:=read_trace (high_at p) y) (suffix:=nil).
    + eapply reload_reaches;[exact (Al d (proj1 (proj1 (proj1 D))))|exact Hi].
    + apply DoneLoad.
  - apply ChangeLoad. apply ChangeLoad. rewrite !zero_extend_64.
    apply InspectLoad. unfold sp0 in S. simplify_regs. rewrite S.
    apply ChangeLoad. apply InspectLoad. simplify_regs. rewrite F.
    unfold popped,up,sp,u,t,clear_guard. simplify_regs. apply DoneLoad.
Qed.
Print Assumptions finish_reload.
