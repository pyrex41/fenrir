(* M6 bridge: the checked overflow reporter has one exact observable result.
   This packages the architectural reporter contract with the application
   observation, while retaining the host write and string-buffer premises. *)
Require Import DiagnosticBytes.

Definition overflow_observation (write:host) (l:launch) : observation :=
  (resume l, stack l, 1, [prefix; site], message).

Theorem overflow_report_bridge write l m :
  full_write write -> strings m -> load 8 m slot = message ->
  ram_report write l m caller 1 = Some (overflow_observation write l).
Proof.
  intros W S Cell.
  unfold overflow_observation.
  exact (ram_report_exact write l m W S Cell).
Qed.

Theorem overflow_application_bridge write l :
  full_write write ->
  report write l failed = Some (resume l, stack l, 1, [prefix; site], message).
Proof.
  intro W. exact (report_bad write l W).
Qed.

Print Assumptions overflow_report_bridge.
Print Assumptions overflow_application_bridge.
