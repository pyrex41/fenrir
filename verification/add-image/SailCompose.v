(* Every successful sequential Sail execution of the linked word has
   the same sum and overflow verdict as the captured KLambda call.
   Establish existence as well as agreement, so this is nonvacuous. *)
Require Import Link CheckedAdd AddFlag Call.
Require Import SailStdpp.Base.
Require Import armv9_types armv9.
Require Import BuriArm.BuriArmSeq SailDecode SailArithmetic SailStep.
Import Defs.
Open Scope Z.

Theorem sail_checked_add P W respond tick (w:W) rs :
  stack_limit P = None ->
  Z.ltb (register_lookup SEE rs) 15 = true ->
  let x := sint (register_lookup R1 rs) in
  let y := sint (register_lookup R0 rs) in
  let ins := __DecodeA64 (Image.entry + 4) fen_word in
  (exists rs', sexec rs ins rs' tt) /\
  exists a b n v, represents a x /\ represents b y /\
    krun P W respond tick n
      (Cfg (Ret (VPartial arithmetic_name [])) [KApply (parameters a b)] linked) w =
      VDone [] (Normal v) /\
    forall rs' u, sexec rs ins rs' u ->
      let flag := ProcState_V (register_lookup PSTATE rs') in
      let sum := sint (register_lookup R0 rs') in
      ((~ I64 (x+y) /\ v = overflow /\ flag = ('b"1" : mword 1)) \/
       (I64 (x+y) /\ sum = x+y /\ flag = ('b"0" : mword 1) /\
        exists str, represents str sum /\ v = success str)).
Proof.
  intros S Guard x y ins. split.
  - exists (final_regs rs). apply (adds_model (Image.entry+4) rs (final_regs rs) tt Guard). auto.
  - assert (X:I64 x) by apply signed_range.
    assert (Y:I64 y) by apply signed_range.
    destruct (text_total x X) as [a A]. destruct (text_total y Y) as [b B].
    destruct (checked_word_run P W respond tick w a b x y S A B) as [n [v [R E]]].
    exists a,b,n,v. split; [exact A|]. split; [exact B|]. split; [exact R|].
    intros rs' u Exec flag sum.
    destruct (adds_observation (Image.entry+4) rs rs' u Guard Exec) as [Result F].
    change (sum = low_signed (x+y)) in Result.
    change (flag = (if overflow_bit x y then 'b"1" else 'b"0" : mword 1)) in F.
    destruct (flag_correct x y X Y) as [I T].
    destruct (overflow_bit x y).
    + left. split; [now apply I|auto].
    + right. rewrite (T eq_refl) in Result, E.
      destruct E as [str [Rep V]]. split; [exact (proj1 Rep)|].
      split; [exact Result|]. split; [exact F|]. rewrite Result. now exists str.
Qed.
Print Assumptions sail_checked_add.
