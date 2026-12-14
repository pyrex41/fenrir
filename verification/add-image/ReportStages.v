(* Refine any reporter return through both diagnostic writes and caller reload. *)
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
Require Import SiteReady SiteDecode SiteWrite.
Require Import SiteExecution SiteWalk.
Require Import SailGuarded SailReturnSafe.
Require Import HelperReturn.
Require Import HelperBytes PlainLoad SampleReload Reload ReloadPair.
Require Import DecodedReload.
Require Import ReporterReturn DiagnosticBytes Loaded.
Require Import WrapperSelect AfterReport.
Require Import WrapperEntry PrefixWords PrefixSteps PrefixCall.
Require Import PrefixOutput ConsoleWords ConsoleMoves ConsoleJump ConsoleRoute WriteNumber.
Require Import WriteRequest.
Require Import HostReply ConsoleReturn.
Require Import PrefixRequest HostReturn.

Require Import LocationPage PrefixDelivered.

Require Import ReadWord SailReceive.

Require Import LocationRead LocationStage.
Require Import LocationFinish LocationWord LocateAfterPrefix.

Require Import LocationDecode.

Require Import ScanEntry ScanStart.

Require Import ScanPath ScanValues ScanRead ScanIndex.

Require Import ScanInputs ScanStage ScanReceive.
From stdpp.bitvector Require Import definitions.
Open Scope Z.

Require Import ScanDecode ScanReply.

Require Import ScanFinish ScanRun.

Require Import ScanResult ScanDecision ScanIncrement ScanBranch ScanTotal.
Require Import ScanFetch.

Require Import ScanFields.

Require Import ScanIteration.

Require Import ScanLoop ScanLength ScanTrim ScanTrace.
Require Import ScanComplete SiteConsole.

Require Import SiteDelivery.

Require Import SiteOutput CallerRead CallerBytes RuntimeReturn RuntimeStatus.


Require Import OutputReturn.
Definition report_stage rs post :=
  stage post (reset rs)
    (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8)) (cons (Name SEE) nil).

Lemma extend_branch l ram rs :
  report_stage rs (through_report l ram rs) ->
  report_stage rs (through_branch l ram rs).
Proof.
  intros H.
  unfold report_stage in *.
  eapply refine_stage;[exact H|]. intros s m C.
  split;[exact C|]. intros target U z Z last End.
  destruct C as (Reload&Return).
  destruct (proj2 (proj1 Reload) target U) as (_&_&_&_&_&_&K).
  destruct (K z Z) as (R&_&_&P&E).
  destruct (after_report z last R P E End) as (Exist&All).
  split;[exact Exist|]. intros next N.
  destruct (All _ N) as (Ready&Fetch&PC&Enc&Stack).
  destruct (proj2 Reload target U z Z) as (_&Frame&_).
  destruct (proj2 (final_return _ R P E) _ End) as (_&_&_&Back&_).
  rewrite Stack,Back,Frame. split;[exact Ready|]. split;[exact Fetch|]. now auto.
Qed.
Print Assumptions extend_branch.

Lemma extend_prefix x y ram rs :
  strings ram -> let l := sample_layout x y in
  report_stage rs (through_branch l ram rs) ->
  report_stage rs (through_prefix l ram rs).
Proof.
  intros Initial l H.
  unfold report_stage in *.
  eapply refine_stage;[exact H|]. intros s m C.
  split;[exact C|]. intros target U after z Z last End next N.
  destruct (proj2 (proj2 C target U z Z last End) next N) as (Ready&_&PC&Enc&Stack).
  destruct (proj2 (proj1 (proj1 (proj1 C))) target U) as (_&_&_&_&Other&_).
  destruct (two_views x y) as (L&_).
  exact (console_arguments l after next (preserve_strings _ _ _ _ after L Initial Other)
    Ready PC Enc Stack).
Qed.
Print Assumptions extend_prefix.

Lemma extend_request l ram rs :
  report_stage rs (through_prefix l ram rs) ->
  report_stage rs (through_request l ram rs).
Proof.
  intros H.
  unfold report_stage in *.
  eapply refine_stage;[exact H|]. intros s m C.
  split;[exact C|]. intros target U after z Z last End next N c K.
  exact (prefix_request l after c (proj2 (proj2 C target U z Z last End next N) c K)).
Qed.
Print Assumptions extend_request.

Lemma extend_delivery l ram rs write :
  full_write write -> report_stage rs (through_request l ram rs) ->
  report_stage rs (through_delivery write l ram rs).
Proof.
  intros W H.
  unfold report_stage in *.
  eapply refine_stage;[exact H|]. intros s m C.
  split;[exact C|]. intros target U after z Z last End next N c K.
  exact (deliver_prefix write l after c W (proj2 (proj2 (proj1 C) target U z Z last End next N) c K)).
Qed.
Print Assumptions extend_delivery.

Lemma extend_scan_entry x y ram rs write :
  strings ram -> let l := sample_layout x y in
  report_stage rs (through_delivery write l ram rs) ->
  report_stage rs (through_scan_entry write l ram rs).
Proof.
  intros Initial l H.
  unfold report_stage in *.
  eapply refine_stage;[exact H|]. intros s m D.
  split;[exact D|]. intros t target U after z Z endreg End next N c K req Run last out n chunk W.
  split;[|exact (scan_after_delivery _ _ _ _ _ _ D target U z Z endreg End next N c K req Run last out n chunk W)].
  destruct D as (C&Delivery).
  destruct (proj2 (proj2 (Delivery target U z Z endreg End next N c K) req Run)
    last out n chunk W) as (_&Mem&_).
  destruct (proj2 (proj1 (proj1 (proj1 (proj1 (proj1 C))))) target U) as (_&_&_&_&Other&_).
  destruct (two_views x y) as (L&_).
  assert (S:strings out) by (rewrite Mem; exact (preserve_strings _ _ _ _ after L Initial Other)).
  split;[exact S|]. intros r d i R G Bound. exact (index_read _ _ _ _ R G S Bound).
Qed.
Print Assumptions extend_scan_entry.

Lemma extend_output l ram rs write :
  full_write write -> report_stage rs (through_scan_entry write l ram rs) ->
  report_stage rs (through_output write l ram rs).
Proof.
  intros Full H.
  unfold report_stage in *.
  eapply refine_stage;[exact H|]. intros s m D.
  split;[exact D|]. intros t target U after z Z endreg End next N c K req Run last out n chunk W r Locate z0 Clear.
  destruct (proj2 D target U z Z endreg End next N c K req Run last out n chunk W) as (Inputs&_&Enter).
  pose proof (proj2 (proj1 D) target U z Z endreg End next N c K) as Delivered.
  destruct (proj2 (proj2 Delivered req Run) last out n chunk W) as (_&_&_&First&_).
  eapply refine_stage;[exact (scan_from_entry _ _ _ Inputs (Enter r Locate) _ Clear)|].
  intros s0 m0 (Read&Begin&All). split;[exact Read|]. split;[exact Begin|].
  intros u Advance start Zero.
  exact (finish_output write l out chunk start Inputs Full First (All u Advance start Zero)).
Qed.
Print Assumptions extend_output.

Lemma extend_runtime x y ram rs write :
  load 8 ram (uint caller_slot) = uint runtime_link -> let l := sample_layout x y in
  report_stage rs (through_output write l ram rs) ->
  report_stage rs (through_runtime write l ram rs).
Proof.
  intros Saved l H.
  unfold report_stage in *.
  eapply refine_stage;[exact H|]. intros s m D.
  split;[exact D|]. intros t target U after z Z endreg End next N c K req Run last out n chunk W r Locate z0 Clear.
  pose proof (after_output_saved x y write ram rs s m D target U) as Preserved.
  pose proof (proj2 (proj1 (proj1 D)) target U z Z endreg End next N c K) as Delivered.
  destruct (proj2 (proj2 Delivered req Run) last out n chunk W) as (_&Mem&_).
  assert (Link:load 8 out (uint caller_slot) = uint runtime_link)
    by (rewrite Mem,Preserved;exact Saved).
  eapply refine_stage;[exact (proj2 D target U z Z endreg End next N c K req Run last out n chunk W r Locate z0 Clear)|].
  intros s0 m0 (Read&Begin&All). split;[exact Read|]. split;[exact Begin|].
  intros u Advance start Zero.
  eapply scan_postcondition;[exact (All u Advance start Zero)|].
  intros exit Done. split;[exact Done|]. intros t2 Trim c2 Call.
  exact (exit_after_site x y write out c2 (proj1 (proj2 (proj2 Done t2 Trim) c2 Call)) Link).
Qed.
Print Assumptions extend_runtime.
