(*
   Top-level architecture for the first source-to-image theorem.

   This file deliberately states the universal contract separately from the
   already checked bounded/local summaries.  [complete_application_contract]
   is the remaining composition premise.  Keeping it named and quantified
   makes the open dependency visible and prevents a local execution witness
   from being mistaken for the theorem about every permitted execution.
*)
Require Import Application.
Open Scope Z_scope.

Record source_identity := SourceIdentity {
  source_path : string;
  source_hash : Z
}.

Record image_identity := ImageIdentity {
  image_hash : Z;
  image_entry : Z
}.

Record observation_contract := ObservationContract {
  observed_status : Z;
  observed_output : list Z;
  observed_diagnostic : list Z;
  observed_faults : list Z;
  observed_writes : list (Z * list Z);
  observed_effects : list Z
}.

Record permitted_execution (x y : Z) := PermittedExecution {
  launch_state : launch;
  source_id : source_identity;
  image_id : image_identity;
  observation : observation_contract;
  terminates : Prop;
  source_bound : source_path source_id = "verification/add-image/pair.fen"%string;
  operands_bound : valid launch_state x y;
  image_bound : image_entry image_id = app;
  no_unexpected_faults : observed_faults observation = nil;
  no_unexpected_writes :
    forall p bs, In (p,bs) (observed_writes observation) ->
      p = 1 /\ (List.length bs <= 64)%nat;
  no_unexpected_effects : observed_effects observation = nil
}.

(* Exact branch contract, with the source location retained as bytes. *)
Definition overflow_observation (o : observation_contract) : Prop :=
  observed_status o = 1 /\
  observed_output o = nil /\
  observed_diagnostic o = site_bytes.

Definition pair_contract (x y : Z) (e : permitted_execution x y) : Prop :=
  I64 x /\ I64 y /\ terminates e /\
  ((I64 (x+y) /\ observed_status (observation e) = 0 /\
      observed_output (observation e) = bits (x+y) /\
      observed_diagnostic (observation e) = nil) \/
   (~ I64 (x+y) /\ overflow_observation (observation e))) /\
  observed_faults (observation e) = nil /\
  observed_effects (observation e) = nil.

(* M1/M7 statement.  The only premise is the still-open composition of the
   retained source, compiler image, and permitted execution semantics. *)
Definition complete_application_contract : Prop :=
  forall x y, I64 x -> I64 y ->
    forall e : permitted_execution x y, pair_contract x y e.

Theorem checked_addition_graduation :
  complete_application_contract ->
  forall x y, I64 x -> I64 y ->
    forall e : permitted_execution x y, pair_contract x y e.
Proof. intros H x y X Y e. exact (H x y X Y e). Qed.

(* The theorem above is intentionally not presented as closure.  This audit
   marker is consumed by the dashboard and must be replaced by an independently
   checked proof of [complete_application_contract]. *)
Definition graduation_open : Prop := ~ complete_application_contract.

