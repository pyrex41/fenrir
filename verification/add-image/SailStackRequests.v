(* Prove that each decoded stack instruction reaches the first request
   after the per-instruction SEE reset in the constructed state. *)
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
Require Import SailFirst SailStore.

Definition mark_pair k rs := register_set SEE k (reset rs).
Definition stack_ready rs :=
  direct rs /\ setup rs /\ labels rs /\ IsAligned__1 (sp rs) 16 = true.

Lemma mark_ready k rs : stack_ready rs ->
  let t := mark_pair k rs in
  user_branch t /\ labels t /\ inputs_ok t /\ fixed_fields t /\ access_ok t /\ sp t = sp rs.
Proof.
  intros (D&S&L&A) t.
  assert (Dt:direct t) by (unfold direct,user_branch,t,mark_pair,reset;simplify_regs;exact D).
  assert (St:setup t) by (unfold setup,fixed_fields,sp0,t,mark_pair,reset;simplify_regs;exact S).
  assert (P:sp t = sp rs) by (unfold sp,t,mark_pair,reset;simplify_regs;reflexivity).
  split; [exact (proj1 Dt)|]. split.
  - unfold labels,t,mark_pair,reset. simplify_regs. exact L.
  - split; [apply prepare_pair;try assumption;now rewrite P|].
    split; [exact (proj1 (proj2 St))|]. split; [now apply access_ready|exact P].
Qed.

Definition saving rs :=
  let t := mark_pair 616 rs in
  stage (stack_request MemOp_STORE save_rest t) (reset rs)
    (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 8)) (cons (Name SEE) nil).
Definition loading rs :=
  let t := mark_pair 609 rs in
  stage (stack_request MemOp_LOAD load_rest t) (reset rs)
    (__DecodeA64 (uint (register_lookup _PC rs)) (at_body 12)) (cons (Name SEE) nil).

Lemma decoded_save rs : stack_ready rs ->
  IsAligned__1 (add_vec_int (down (sp rs)) 0) 8 = true -> saving rs.
Proof.
  intros H A. destruct (mark_ready 616 _ H) as (U&L&I&F&R&P).
  unfold saving. rewrite push_transfer. apply Inspect.
  assert (G:register_lookup SEE (reset rs) = -1)
    by (unfold reset;rewrite register_lookup_set;reflexivity).
  rewrite G. apply Update. apply save_first;[exact U|exact L|exact I|exact F|].
  apply can_store; [exact R|]. fold (mark_pair 616 rs). now rewrite P.
Qed.

Lemma decoded_load rs : stack_ready rs ->
  IsAligned__1 (add_vec_int (sp rs) 0) 8 = true -> loading rs.
Proof.
  intros H A. destruct (mark_ready 609 _ H) as (U&L&I&F&R&P).
  unfold loading. rewrite pop_transfer. apply Inspect.
  assert (G:register_lookup SEE (reset rs) = -1)
    by (unfold reset;rewrite register_lookup_set;reflexivity).
  rewrite G. apply Update. apply load_first;[exact U|exact L|exact I|exact F|].
  apply can_load; [exact R|]. fold (mark_pair 609 rs). now rewrite P.
Qed.
Print Assumptions mark_ready.
Print Assumptions decoded_save.
Print Assumptions decoded_load.
