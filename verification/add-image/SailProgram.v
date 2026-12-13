(* Joint result for the exact input schema and the instruction fragments.
   The bridge from the booting guest to the call state is still open. *)
Require Import Link CheckedAdd AddFlag Call Image Run Loaded Request Application
  SourceData Source Program Exit Process.
Require Import SailStdpp.Base.
From stdpp.bitvector Require Import definitions.
Require Import armv9_types armv9.
Require Import SailArithmetic SailJoin SailInvoke SailExclusive.
Import Defs.
Open Scope Z.

Definition frame l := SailJoin.word (stack l - 16).
Definition call_input l :=
  match Request.registers (input l) with
  | Some (b,a) => Some (invoke (SailJoin.word a) (SailJoin.word b) (frame l))
  | None => None
  end.

Lemma frame_ok l x y : valid l x y ->
  uint (frame l) = stack l - 16 /\ uint (frame l) mod 16 = 0.
Proof.
  intros (_&_&_&_&Lo&Align&Hi&_).
  assert (F:uint (frame l) = stack l - 16).
  { unfold frame,SailJoin.word. rewrite word_unsigned,Z_to_bv_unsigned.
    apply bv_wrap_small. change (0 <= stack l - 16 < 18446744073709551616).
    unfold modulus in Hi. lia. }
  rewrite F. split; [reflexivity|]. rewrite Zminus_mod, Align. reflexivity.
Qed.

Definition fragments l x y rc :=
  let a := SailJoin.word x in let b := SailJoin.word y in
  let rs := invoke a b (frame l) in
  call_input l = Some rs /\ entry_state rs /\
  sint (register_lookup R1 rs) = x /\ sint (register_lookup R0 rs) = y /\
  uint (register_lookup SP_EL0 rs) = stack l - 16 /\
  uint (register_lookup SP_EL0 rs) mod 16 = 0 /\
  agrees a b (frame l) rc.

Lemma placement l x y : valid l x y -> I64 x -> I64 y ->
  fragments l x y (if overflow_bit x y then 1 else 0).
Proof.
  intros L X Y. unfold fragments. cbv zeta. split.
  - unfold call_input. destruct L as (_&_&_&_&_&_&_&_&R).
    rewrite R, (register_order _ _ X Y). reflexivity.
  - destruct (entry_possible (SailJoin.word x) (SailJoin.word y) (frame l))
      as (H&A&B&SP).
    rewrite A,B,SP,(embed _ X),(embed _ Y).
    destruct (frame_ok _ _ _ L) as (F&G).
    pose proof (decision (SailJoin.word x) (SailJoin.word y) (frame l)) as D.
    rewrite (embed _ X),(embed _ Y) in D.
    split; [exact H|]. split; [reflexivity|]. split; [reflexivity|].
    split; [exact F|]. split; assumption.
Qed.

Theorem source_and_fragments P W respond tick (w:W) x y l write flags scratch old :
  stack_limit P = None -> I64 x -> I64 y ->
  valid l x y -> full_write write ->
  exists a b c n v level status chunks cell,
    represents a x /\ represents b y /\
    from_source source_bytes a b = Some c /\
    krun P W respond tick n c w = VDone [] (Normal v) /\
    parse_quiet (arguments x y) = Some (level,input l) /\
    registers (input l) = Some (y,x) /\
    fragments l x y status /\
    application write l flags scratch old = Some (0x1000f0,stack l,status,chunks,cell) /\
    exit_observation level status = Some (0x1029c4,94,status,-48,true) /\
    ((~ I64 (x+y) /\ observe v = Some (expected overflow "unwind") /\
      status = 1 /\ chunks = [Loaded.prefix;Application.site] /\ cell = message) \/
     (I64 (x+y) /\ (exists s, represents s (x+y) /\
       observe v = Some (expected (outcome_ok s) "value")) /\
      status = 0 /\ chunks = [Request.bits (x+y)] /\ cell = old)).
Proof.
  intros S X Y L F.
  destruct (quiet_process P W respond tick w x y l write flags scratch old S X Y L F)
    as (a&b&c&n&v&lev&rc&out&cell&A&B&Init&Eval&Cmd&App&Final&Verdict).
  exists a,b,c,n,v,lev,rc,out,cell.
  split; [exact A|]. split; [exact B|]. split; [exact Init|].
  split; [exact Eval|]. split; [exact Cmd|]. split.
  - destruct L as (_ & _ & _ & _ & _ & _ & _ & _ & E).
    rewrite E. exact (register_order _ _ X Y).
  - split.
    + pose proof (placement _ _ _ L X Y) as Arm.
      destruct (flag_correct _ _ X Y) as [V _].
      destruct Verdict as [(Bad & _ & -> & _)|(Good & _ & -> & _)].
      * rewrite (proj2 V Bad) in Arm. exact Arm.
      * destruct (overflow_bit x y); [exfalso;exact (proj1 V eq_refl Good)|exact Arm].
    + split; [exact App|]. split; [exact Final|exact Verdict].
Qed.
Print Assumptions frame_ok.
Print Assumptions placement.
Print Assumptions source_and_fragments.
