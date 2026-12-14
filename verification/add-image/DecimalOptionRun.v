(* Composition of local instruction projections. No claim about the
   intervening runtime calls, the creation of the parser frame, or boot. *)
Require Import Link CheckedAdd AddFlag FrameBytes DiagnosticBytes ArgumentBytes
  DecimalQuietCopy DecimalOptionMatch DecimalQuietCompare DecimalOptionRam
  DecimalQuietSetter QuietMemory DecimalPrepared WrapperSeed.
Require DecimalProcess DecimalRequest DecimalLoaded DecimalCall SpaceSlice.
Open Scope Z_scope.

Definition classify_space b :=
  match DecimalLoaded.code 0x101960 5 with
  | Some ws => SpaceSlice.space_words ws b
  | None => None end.

Definition match_and_set a b r (m:memory) :=
  match compare_loaded m with
  | Some (p,v) =>
    if ((p =? 0x101e78) && (v =? 0))%bool then
      match classify_space (m (arg_base+13)) with
      | Some 1 => setup_run 5 (option_start a b r m)
      | _ => None end
    else None
  | None => None end.

Lemma quiet_calls :
  DecimalCall.decode 0x101e74 0x97fffec3 = DecimalCall.Call 0x101980 /\
  DecimalLoaded.read_at 5 0x101e78 4 = Some 0x340000c0 /\
  DecimalLoaded.code 0x101e90 3 = Some [0x39403660;0x97fffeb3;0x35000060] /\
  DecimalCall.decode 0x101e94 0x97fffeb3 = DecimalCall.Call 0x101960 /\
  DecimalLoaded.read_at 5 0x101ea4 4 = Some 0x91003673 /\
  DecimalLoaded.read_at 5 0x100074 4 = Some 0xf9000040 /\
  classify_space 32 = Some 1 /\ classify_space 14 = Some 0.
Proof. vm_compute. repeat split. Qed.

Theorem quiet_to_prepared x y a b r : I64 x -> I64 y ->
  let m := copy_quiet (option_ram x y) in
  DecimalProcess.parse_quiet (bytes m arg_base 143) =
    Some (0,DecimalRequest.request x y) /\
  match_and_set a b r m = Some (option_return (set_level m 0)) /\
  forall result, match_and_set a b r m = Some result ->
    cursor result = 0x101eb0 /\ log_level (contents result) = 0 /\
    decimal_prepared x y (publish_input (contents result)) wrapper_registers.
Proof.
  intros X Y m. destruct (linked_compare x y X Y) as (_&Compare&_&Sep).
  destruct (decimal_option_match x y X Y) as (Args&_).
  destruct quiet_calls as (_&_&_&_&_&_&Space&_).
  assert (Run:match_and_set a b r m = Some (option_return (set_level m 0))).
  { unfold match_and_set,m. rewrite Compare,Sep,Space. apply linked_setter. }
  split;[unfold m;rewrite Args;apply DecimalProcess.parse_request|].
  split;[exact Run|]. intros result H. rewrite Run in H. injection H as Eq. subst result.
  split;[reflexivity|]. split;[exact (level_readback m)|].
  exact (matched_prepared x y X Y).
Qed.
Print Assumptions quiet_to_prepared.
