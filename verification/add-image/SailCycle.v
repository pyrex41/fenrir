Require Import Coq.Strings.String Coq.Lists.List.
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep SailDecode SailSafety SailRetry SailHandler.
Import Defs ListNotations.
Open Scope string_scope.
Open Scope Z.

Inductive operation := SetSEE | TopLevel | CycleEnd.

Fixpoint parse_body (lines:list string) : option (list operation) :=
  match lines with
  | ["  ()"; "}"] => Some []
  | line :: more =>
    match parse_body more with
    | None => None
    | Some rest =>
      if String.eqb line "  SEE = -1;" then Some (SetSEE :: rest)
      else if String.eqb line "  __TopLevel();" then Some (TopLevel :: rest)
      else if String.eqb line "  __CycleEnd();" then Some (CycleEnd :: rest)
      else None
    end
  | [] => None end.

Definition parse_step (lines:list string) :=
  match lines with
  | "function step_model() = {" :: rest => parse_body rest
  | _ => None end.
Definition command (op:operation) : M unit :=
  match op with
  | SetSEE => write_reg SEE (-1)
  | TopLevel => __TopLevel tt
  | CycleEnd => __CycleEnd tt
  end.

Fixpoint execute (ops:list operation) : M unit :=
  match ops with
  | [] => returnM tt
  | op::rest => command op >> execute rest end.

Require Import StepSource.

Definition step_model := option_map execute (parse_step driver_lines).
Lemma wrapper_order : parse_step driver_lines = Some [SetSEE; TopLevel; CycleEnd].
Proof. reflexivity. Qed.

Definition cycle_tail : M unit := __TopLevel tt >> (__CycleEnd tt >> returnM tt).
Theorem reset_first : step_model = Some (write_reg SEE (-1) >> cycle_tail).
Proof. unfold step_model. rewrite wrapper_order. reflexivity. Qed.

Lemma reset_prefix rs (m:M unit) s a :
  sexec rs (write_reg SEE (-1) >> m) s a <-> sexec (reset rs) m s a.
Proof.
  split; intro H; [apply sexec_invert in H|apply SWrite];exact H.
Qed.

Theorem wrapper_transition rs m s a :
  step_model = Some m ->
  (sexec rs m s a <-> sexec (reset rs) cycle_tail s a).
Proof.
  rewrite reset_first. intro H. injection H as <-. apply reset_prefix.
Qed.

Theorem running_add rs :
  live rs ->
  safe (reset rs) (__DecodeExecute __A64 fen_word) /\
  forall s u, sexec (reset rs) (__DecodeExecute __A64 fen_word) s u <->
              s = final_regs (reset rs) /\ u = tt.
Proof.
  intro L. assert (R : live (reset rs)).
  { unfold live,reset. repeat rewrite irrelevant_register_set by reflexivity. exact L. }
  destruct (normal_decode _ _ R (safe_after_reset _ rs)) as [Safe Step].
  split; [exact Safe|]. intros s u. rewrite Step. apply restarted.
Qed.

Lemma missing_prefix :
  parse_step (List.remove string_dec "  SEE = -1;" driver_lines) <>
  Some [SetSEE; TopLevel; CycleEnd].
Proof. discriminate. Qed.
Print Assumptions missing_prefix.
Print Assumptions wrapper_order.
Print Assumptions reset_first.
Print Assumptions wrapper_transition.
Print Assumptions running_add.
