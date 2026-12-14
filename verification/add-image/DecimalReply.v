(* Successful one-byte RAM writes. The store also updates the base register. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmAdds.
Require Import SailStage SailOpening SailParameters SailFields SailNext
  SiteWalk ByteReply ByteWrite ScanReply StoreReturn OutputRun FrameBytes
  DecimalIssue ResultStore SailAlignmentCheck.
Import Defs.
Open Scope Z.

Definition write_cursor rs p := register_set R5 p rs.

Lemma cursor_return rs ram p out last :
  register_lookup SPESampleInFlight rs = false ->
  (output_run ram rs (X_set 5 64 p >> read_reg SPESampleInFlight >>= fun b =>
    if b then SPESampleGeneralPurposeLoadStore tt else returnM tt) out last tt <->
   last = write_cursor rs p /\ out = ram).
Proof.
  intro F. unfold write_cursor.
  assert (Idle : register_lookup SPESampleInFlight (register_set R5 p rs) = false)
    by (simplify_regs; exact F).
  replace (X_set 5 64 p) with ((write_reg R5 p : M unit)).
  2: { change ((write_reg R5 p : M unit) = write_reg R5 (zero_extend p 64)).
       rewrite zero_extend_64. reflexivity. }
  split.
  - intro Run. apply output_invert in Run.
    exact (proj1 (idle_return _ _ (fun flag => if flag then SPESampleGeneralPurposeLoadStore tt
      else returnM tt) out last Idle eq_refl) Run).
  - intro H. apply OPut.
    exact (proj2 (idle_return _ _ (fun flag => if flag then SPESampleGeneralPurposeLoadStore tt
      else returnM tt) out last Idle eq_refl) H).
Qed.

Definition update_byte ram rs :=
  replace_byte ram (uint (previous_byte rs)) (uint (low_byte rs)).
Definition written rs ram s (m:Mon unit) :=
  s = clear_guard rs /\ forall out last,
    output_run ram s m out last tt <->
    last = write_cursor s (previous_byte rs) /\ out = update_byte ram rs.

Lemma pending_exact rs ram d i :
  ready_at rs -> plain_gpr MemOp_STORE d ->
  (i < 64)%nat -> uint (previous_byte rs) = result_base + Z.of_nat i ->
  stage (written rs ram) rs (pending_byte rs d) (cons (Name InGuardedPage) nil).
Proof.
  intros Ready D L A.
  pose proof (result_store rs ram _ d (low_byte rs) i Ready D L A) as H.
  destruct (valid_fields _ (proj1 (ready_clear _ Ready))) as (_&_&(_&_&F)&_).
  unfold pending_byte,bind0.
  eapply stage_three; [exact H|].
  intros t rest (->&Store).
  destruct Store as [a r k Addr Pa Va Kind Tr Tag Val Out Reply Err].
  assert (W:apply_write r ram = update_byte ram rs).
  { unfold apply_write,update_byte. rewrite Pa,Val,(proj2 (proj2 Addr)),octet_unsigned.
    reflexivity. }
  split; [reflexivity|]. intros out last. split.
  - intro Run. apply output_invert in Run. destruct Run as (_&b&Rest).
    rewrite Reply,W in Rest. exact (proj1 (cursor_return _ _ _ _ _ F) Rest).
  - intros (->&->). eapply OWrite with (b:=None). rewrite W,Reply.
    exact (proj2 (cursor_return _ _ _ _ _ F) (conj eq_refl eq_refl)).
Qed.
Print Assumptions pending_exact.
