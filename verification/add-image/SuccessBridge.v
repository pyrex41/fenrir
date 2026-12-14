(* Exact successful observation bridge for the checked-addition application.
   The formatter emits the fixed-width, MSB-first ASCII representation
   defined by Request.bits.  This lemma keeps the application observation
   tied to that byte-level definition and the mathematical sum. *)
Require Import Application.
Open Scope Z_scope.

Definition success_observation (write : host) (l : launch) (z old : Z) :
    observation := (resume l, stack l, 0, [Request.bits z], old).

Lemma success_observation_exact write l z old :
  full_write write ->
  report write l (good z old) = Some (success_observation write l z old).
Proof.
  intro Full.
  unfold success_observation.
  exact (report_good write l z old Full).
Qed.

Lemma success_output_for_sum write l x y old :
  I64 x -> I64 y -> I64 (x + y) -> full_write write ->
  report write l (good (x + y) old) =
    Some (resume l, stack l, 0, [Request.bits (x + y)], old).
Proof.
  intros X Y Sum Full.
  exact (success_observation_exact write l (x + y) old Full).
Qed.

Print Assumptions success_observation_exact.
Print Assumptions success_output_for_sum.
