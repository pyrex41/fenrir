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

(* Peel one executed computation under the three remaining binds without
   normalizing any of Sail's memory machinery. *)
Lemma resume3 A B C D rs t s (m:Mon A) (f:A -> Mon B) (g:B -> Mon C) (h:C -> Mon D) x y :
  sexec rs m t x -> sexec t (f x >>= g >>= h) s y ->
  sexec rs (m >>= f >>= g >>= h) s y.
Proof.
  intros H E. induction H.
  - exact E.
  - apply SRead. now apply IHsexec.
  - apply SWrite. now apply IHsexec.
  - eapply SChoose. now apply IHsexec.
  - eapply SOther;[eassumption|]. now apply IHsexec.
Qed.

Lemma resume4 A B C D E0 rs t s (m:Mon A) (f:A -> Mon B) (g:B -> Mon C) (h:C -> Mon D) (j:D -> Mon E0) x y :
  sexec rs m t x -> sexec t (f x >>= g >>= h >>= j) s y ->
  sexec rs (m >>= f >>= g >>= h >>= j) s y.
Proof.
  intros H E. induction H.
  - exact E.
  - apply SRead. now apply IHsexec.
  - apply SWrite. now apply IHsexec.
  - eapply SChoose. now apply IHsexec.
  - eapply SOther;[eassumption|]. now apply IHsexec.
Qed.

Definition low_at (p:mword 64) := add_vec_int p 0.
Definition high_at (p:mword 64) := add_vec_int p 8.
Definition save_contract l mapping rs :=
  let p := down (sp rs) in
  sp0 rs /\ register_lookup SPESampleInFlight rs = false /\
  aligned_write rs (high_at p) /\
  store_at l mapping rs (low_at p) (register_lookup R1 rs) /\
  store_at l mapping rs (high_at p) (register_lookup R30 rs).
Definition pair_supply mapping rs p op :=
  supplied mapping rs (low_at p) op /\ supplied mapping rs (high_at p) op.

Lemma save_runs l mapping rs d :
  save_contract l mapping rs ->
  pair_supply mapping rs (down (sp rs)) MemOp_STORE -> descriptor_ok MemOp_STORE d ->
  sexec rs (save_rest rs d) (register_set SP_EL0 (down (sp rs)) rs) tt.
Proof.
  intros (SP&Idle&A&W1&W2) (S1&S2) D.
  pose proof (store_exec _ _ _ _ _ _ W1 S1 D) as First.
  pose proof (store_exec _ _ _ _ _ _ W2 S2 D) as Second.
  pose proof (reaches_progress _ _ _ _ _ _ (A d _ (proj1 D)) Second) as Next.
  unfold save_rest,bind0. eapply resume3.
  - eapply run_bind;[exact First|exact Next].
  - now apply push_tail.
Qed.

Definition site_contract l mapping rs :=
  register_lookup SPESampleInFlight rs = false /\
  store_at l mapping rs (dest rs) (register_lookup R0 rs).

Lemma site_runs l mapping rs d :
  site_contract l mapping rs -> supplied mapping rs (dest rs) MemOp_STORE ->
  descriptor_ok MemOp_STORE d -> sexec rs (site_rest rs d) rs tt.
Proof.
  intros (Idle&W) S D. unfold site_rest,bind0.
  eapply resume3; [exact (store_exec _ _ _ _ _ _ W S D)|].
  apply SRead. rewrite Idle. constructor.
Qed.

Definition load_contract mapping rs :=
  sp0 rs /\ register_lookup SPESampleInFlight rs = false /\
  reads rs (fun b => b = false) (BigEndian AccessType_GPR) /\
  aligned_read rs (high_at (sp rs)) /\
  read_at mapping rs (low_at (sp rs)) /\ read_at mapping rs (high_at (sp rs)).

Lemma load_runs mapping rs ram d (x y:mword 64) :
  load_contract mapping rs ->
  pair_supply mapping rs (sp rs) MemOp_LOAD -> descriptor_ok MemOp_LOAD d ->
  load 8 (view mapping ram) (uint (low_at (sp rs))) = uint x ->
  load 8 (view mapping ram) (uint (high_at (sp rs))) = uint y ->
  sexec rs (load_rest rs d) (popped rs x y) tt.
Proof.
  intros (SP&Idle&B&A&R1&R2) (S1&S2) D X Y.
  pose proof (read_exec _ _ _ _ _ _ R1 S1 B X D) as First.
  pose proof (read_exec _ _ _ _ _ _ R2 S2 B Y D) as Second.
  pose proof (reaches_progress _ _ _ _ _ _ (A d (proj1 D)) Second) as Next.
  unfold load_rest,bind0. eapply resume4.
  - eapply run_bind;[exact First|]. eapply run_bind;[exact Next|]. constructor.
  - now apply pop_tail.
Qed.
Print Assumptions resume3.
Print Assumptions resume4.
Print Assumptions save_runs.
Print Assumptions site_runs.
Print Assumptions load_runs.
