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

Definition store_at l mapping rs p v :=
  forall d, descriptor_ok MemOp_STORE d -> word_write l mapping rs p d v.
Definition read_at mapping rs p :=
  forall d, descriptor_ok MemOp_LOAD d -> word_read mapping rs p d.
Definition supplied mapping rs p op :=
  forall d, descriptor_ok op d ->
    exists a, translation rs p d a /\ readable mapping p a.

Lemma store_exec l mapping rs p v d :
  store_at l mapping rs p v -> supplied mapping rs p MemOp_STORE ->
  descriptor_ok MemOp_STORE d -> sexec rs (single_write p d v) rs tt.
Proof.
  intros W S D. destruct (S d D) as (a&T&A&_).
  exact (store_run _ _ _ _ _ _ _ (W d D) T A).
Qed.

Lemma read_exec mapping rs p d ram (v:mword 64) :
  read_at mapping rs p -> supplied mapping rs p MemOp_LOAD ->
  reads rs (fun b => b = false) (BigEndian AccessType_GPR) ->
  load 8 (view mapping ram) (uint p) = uint v ->
  descriptor_ok MemOp_LOAD d -> sexec rs (single_read p d) rs v.
Proof.
  intros R S B V D. destruct (S d D) as (a&T&A).
  unfold single_read. eapply run_bind;[exact (load_run _ _ _ _ _ _ _ (R d D) T A V)|].
  destruct (reads_progress _ _ _ _ B) as (b&E&->).
  eapply run_bind;[exact E|]. constructor.
Qed.

Lemma push_tail rs p :
  sp0 rs -> register_lookup SPESampleInFlight rs = false ->
  sexec rs ((returnM p >>= fun ptr => SP_set ptr) >>
    read_reg SPESampleInFlight >>= fun b =>
    if b then SPESampleGeneralPurposeLoadStore tt else returnM tt)
    (register_set SP_EL0 p rs) tt.
Proof.
  unfold sp0. intros S F. apply SRead. rewrite S. apply SWrite. apply SRead.
  simplify_regs. rewrite F. constructor.
Qed.

Definition popped rs x y :=
  register_set SP_EL0 (up (sp rs)) (register_set R30 y (register_set R1 x rs)).

Lemma pop_tail rs (x y:mword 64) :
  sp0 rs -> register_lookup SPESampleInFlight rs = false ->
  sexec rs ((returnM (x,y) >>= fun '(a,b) => X_set 1 64 a >> X_set 30 64 b) >>
    (returnM (up (sp rs)) >>= fun ptr => SP_set ptr) >>
    read_reg SPESampleInFlight >>= fun b =>
    if b then SPESampleGeneralPurposeLoadStore tt else returnM tt) (popped rs x y) tt.
Proof.
  intros S F. apply SWrite. apply SWrite. rewrite !zero_extend_64.
  apply push_tail.
  - unfold sp0. simplify_regs. exact S.
  - simplify_regs. exact F.
Qed.
Print Assumptions store_exec.
Print Assumptions read_exec.
Print Assumptions push_tail.
Print Assumptions pop_tail.
