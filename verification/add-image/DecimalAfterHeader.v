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

Require Import SailLegal SailReturnPath.
Require Import BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.
Require Import Link CheckedAdd AddFlag DecimalDigits DecimalFrame DecimalFormatted
  DecimalSend DecimalWriteRequest DecimalHostReply DecimalSendPayload DecimalReturn
  SiteReady SiteWalk CallerRead SailReporter DecimalLoop DecimalInduction DecimalEntry.
Require DecimalApplication.

Require Import DecimalHeaderPointer DecimalHeaderLength DecimalHeaderCall DecimalHeaderEntry
  DecimalSiteCall DecimalStrings DecimalConsoleRound DecimalFailureExit DecimalOne Segment FrameBytes RuntimeReturn ResultFrame.
Require DecimalLoaded DecimalImage.

Require Import DecimalReport DecimalLocationPage DecimalLocationFinish DecimalLocationDecode
  DecimalScanEntry DecimalScanStart DecimalFetch DecimalWords SailSite SailStage.

Definition page_step :=
  decimal_fragment (strict (page_writes (Name R0))) (decimal_word 46).

Definition before_scan write ram rs :=
  (exists last out chunk, reported write ram rs last out chunk) /\
  forall last out chunk, reported write ram rs last out chunk ->
    chunk = DecimalLoaded.prefix /\ out = ram /\
    progresses regstate (cons page_step nil) (enter_scan caller_slot out) last.

Theorem after_header write ram rs :
  DecimalApplication.full_write write -> decimal_strings ram ->
  ready_at rs -> register_lookup _PC rs = Ox"0000000000102AA4" ->
  register_lookup __ThisInstrEnc rs = __A64 -> sp rs = caller_slot ->
  load 8 ram DecimalImage.slot = DecimalImage.message ->
  before_scan write ram rs.
Proof.
  intros W M R P E SP Slot.
  destruct (report_header write ram rs W M R P E) as (Start&All).
  split;[exact Start|]. intros last out chunk Run.
  destruct (All _ _ _ Run) as ((Ready&Enc&PC&Stack)&Mem&Bytes).
  split;[exact Bytes|]. split;[exact Mem|]. subst out.
  eapply segment_step;[intro t;exact (location_page_iff last t PC Enc)|].
  apply enter_from_slot.
  - unfold page_state,pc_next,location_reg,reset,clear_branch. preserve_ready. exact Ready.
  - unfold page_state,pc_next,location_reg,reset,clear_branch. simplify_regs. exact Enc.
  - unfold page_state,pc_next,location_reg,reset,clear_branch,sp. simplify_regs.
    exact (eq_trans Stack SP).
  - unfold page_state,pc_next,location_reg,reset,clear_branch. simplify_regs. rewrite PC. reflexivity.
  - unfold page_state,pc_next,location_reg,reset,clear_branch. simplify_regs. reflexivity.
  - unfold decimal_fetch,page_state,pc_next,location_reg,reset,clear_branch.
    simplify_regs. rewrite PC. vm_compute. reflexivity.
  - exact Slot.
Qed.
Print Assumptions after_header.
