(* The returned W0 still needs an architectural correspondence proof. *)
Require Import Link SailStdpp.Base armv9_types armv9.
Require Import SiteWalk ScanBranch ScanDecision DispatchPath QuietMemory
  SetterProjection QuietSetter SpaceSlice SpaceCover.
Import Defs.
Open Scope Z.
From Coq Require Import Lia.

Theorem classifier_dispatch rs ram x :
  ready_at rs -> register_lookup _PC rs = Ox"0000000000101E98" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  0 <= x < 2^32 -> space_cover x ->
  linked_space x = Some (uint (register_lookup R0 rs)) ->
  (exists out last, whitespace_path rs ram out last) /\
  forall out last, whitespace_path rs ram out last ->
    out = set_level ram 0 /\ project_setup last out = QuietSetter.option_return out.
Proof.
  intros R P E Bound Hit Returned.
  pose proof (proj2 (proj1 (space_exact x Bound)) Hit) as Selected.
  rewrite Selected in Returned.
  assert (One:uint (register_lookup R0 rs) = 1) by congruence.
  apply whitespace_exact;[exact R|exact P|exact E|].
  rewrite test_byte_correct;rewrite One;[reflexivity|lia].
Qed.
Print Assumptions classifier_dispatch.
