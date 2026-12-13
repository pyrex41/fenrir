Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailDecode SailSafety SailControls SailRetry.
Import Defs.
Open Scope Z.

Lemma seen_read A T rs (r : register T) ak k :
  @safe A rs (Interface.Next (Interface.RegRead r ak) k) ->
  safe rs (k (register_lookup r rs)).
Proof. intro H. exact (first_read _ _ _ H). Qed.

Definition live rs :=
  eq_vec (_get_EDSCR_Type_STATUS
    (update_subrange_vec_dec (register_lookup _EDSCR rs) 30 29
     (slice (register_lookup MDCCSR_EL0 rs) 29 2))) ('b"000001") = true.

Ltac take_read H :=
  lazymatch type of H with
  | safe ?rs ?m => let m' := eval hnf in m in
      change (safe rs m') in H; apply seen_read in H
  end.

Theorem retry_is_not_reset rs :
  live rs -> register_lookup SEE rs = 18 ->
  ~ safe rs (__DecodeExecute __A64 fen_word).
Proof.
  intros Live G H. unfold live in Live.
  unfold __DecodeExecute, __TryDecodeExecute, ExecuteA64 in H.
  take_read H. take_read H.
  sx_cbn_in H. rewrite Live in H.
  take_read H. rewrite fenrir_decode in H. take_read H.
  sx_cbn_in H. rewrite G in H.
  exact (reject_fault _ H).
Qed.
Print Assumptions retry_is_not_reset.

Lemma guard_preserves A rs (m:Mon A) (h:exception -> Mon A) :
  safe rs m -> safe rs (try_catch m h) /\
  forall s a, sexec rs (try_catch m h) s a <-> sexec rs m s a.
Proof.
  intro H. induction H as [rs a|rs T r ak k S [Safe IH]|
                          rs T r ak x k W S [Safe IH]|rs ty k S IH].
  - split; [constructor|intros;reflexivity].
  - split; [apply Seen;assumption|]. intros s a. split; intro E;
      apply sexec_invert in E; apply SRead; apply IH; exact E.
  - split; [apply Wrote;assumption|]. intros s a. split; intro E;
      apply sexec_invert in E; apply SWrite; apply IH; exact E.
  - split; [apply Every; intro v; exact (proj1 (IH v))|].
    intros s a. split; intro E; apply sexec_invert in E; destruct E as [v E];
      eapply SChoose with (v:=v); apply (proj2 (IH v)); exact E.
Qed.

Theorem normal_decode rs instr :
  live rs ->
  safe rs (__DecodeA64 (uint (register_lookup _PC rs)) instr) ->
  safe rs (__DecodeExecute __A64 instr) /\
  forall s a, sexec rs (__DecodeExecute __A64 instr) s a <->
             sexec rs (__DecodeA64 (uint (register_lookup _PC rs)) instr) s a.
Proof.
  intros Live Safe. unfold live in Live.
  unfold __DecodeExecute, __TryDecodeExecute, ExecuteA64.
  split.
  - do 3 safe_step. sx_cbn.
    apply guard_preserves. exact Safe.
  - intros s a. split.
    + intro H. do 3 sx_bwd_step H. sx_cbn_in H.
      match type of H with sexec _ (try_catch _ ?h) _ _ =>
        exact (proj1 (proj2 (guard_preserves _ _ _ h Safe) s a) H) end.
    + intro H. do 3 sx_fwd_step. sx_cbn.
      match goal with |- sexec _ (try_catch _ ?h) _ _ =>
        exact (proj2 (proj2 (guard_preserves _ _ _ h Safe) s a) H) end.
Qed.
Print Assumptions guard_preserves.
Print Assumptions normal_decode.
