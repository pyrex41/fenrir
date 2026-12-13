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
From stdpp.bitvector Require Import definitions tactics.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu bv_modu
  bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr bv_or bv_and bv_xor
  bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat bv_add_Z bv_sub_Z bv_mul_Z
  bool_to_bv bv_to_bits.
Definition running_fields rs :=
  register_lookup _EDSCR rs = Ox"00000001" /\
  register_lookup MDCCSR_EL0 rs = Ox"0000000000000000" /\
  register_lookup MDSCR_EL1 rs = Ox"0000000000000000" /\
  register_lookup OSLSR_EL1 rs = Ox"0000000000000000" /\
  register_lookup MDCR_EL3 rs = Ox"0000000000000000" /\
  vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_DoubleLock) = false.

Lemma running_fields_start x y p : running_fields (start x y p).
Proof.
  unfold running_fields,start,inputs. simplify_regs.
  repeat split; try apply bv_eq; vm_compute; reflexivity.
Qed.

Lemma current_label rs : user_branch rs -> labels rs -> translation_fields rs ->
  reads rs (fun ss => ss = SS_Secure) (CurrentSecurityState tt).
Proof.
  intros (F&V&B&S&P&N&EL&T) (RME&TME&MP0&MP1&SCR0&MP3&MP2) _.
  apply SailReadOnly.Lookup. rewrite EL. read_tree. reflexivity. Qed.

Lemma running_status rs : running_fields rs ->
  reads rs (fun b => b = false) (Halted tt).
Proof.
  intros (E&M&_). unfold Halted,or_boolM.
  eapply reads_bind with (P:=fun b => b = true).
  { eapply reads_bind with (P:=fun b => b = true).
    { apply SailReadOnly.Lookup. apply SailReadOnly.Lookup. rewrite E,M. apply Returns. vm_compute. reflexivity. }
    intros b ->. apply Returns. reflexivity. }
  intros b ->. apply Returns. reflexivity.
Qed.
Print Assumptions running_fields_start.
Print Assumptions current_label.
Print Assumptions running_status.
