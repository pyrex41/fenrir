(* Post-reporter memory strings for the decimal image.  The hypotheses are
   byte-range frame conditions, while the right-hand sides are evaluated from
   the specialized DecimalLoaded image. *)
Require Import Link FrameBytes DiagnosticBytes DecimalImage DecimalLoaded DecimalApplication.
Open Scope Z_scope.

Definition decimal_image_ram : memory := fun q =>
  match DecimalLoaded.load_byte DecimalLoaded.loads q with
  | Some (_, b) => b
  | None => 0
  end.

Definition decimal_agrees (m:memory) (p:Z) (n:nat) :=
  forall q, p <= q < p + Z.of_nat n -> m q = decimal_image_ram q.

Lemma decimal_bytes_agree n m p :
  decimal_agrees m p n ->
  DiagnosticBytes.bytes m p n = DiagnosticBytes.bytes decimal_image_ram p n.
Proof.
  revert p. induction n; intros p H; [reflexivity|].
  unfold decimal_agrees in H. rewrite Nat2Z.inj_succ in H.
  cbn [DiagnosticBytes.bytes]. rewrite (H p ltac:(lia)). f_equal.
  apply IHn. intros q Q. apply H. lia.
Qed.

Definition decimal_strings (m:memory) :=
  decimal_agrees m (app+228) 15 /\ decimal_agrees m message (List.length site_bytes).

Lemma decimal_initial_strings : decimal_strings decimal_image_ram.
Proof. split; intros q _; reflexivity. Qed.

Lemma decimal_loaded_strings m : decimal_strings m ->
  bytes m (app+228) 15 = prefix /\
  count_to_zero m message 128 = Some (List.length site) /\
  bytes m message (List.length site) = site.
Proof.
  intros (A&B). split.
  - rewrite (decimal_bytes_agree _ _ _ A). vm_compute. reflexivity.
  - apply count_exact.
    + vm_compute. repeat constructor.
    + vm_compute. repeat constructor;discriminate.
    + change (bytes m message (List.length site_bytes) = (site ++ [0])%list).
      rewrite (decimal_bytes_agree _ _ _ B), (proj2 scan_site). vm_compute. reflexivity.
Qed.

Print Assumptions decimal_loaded_strings.
