(* Connect both dispatch branches to the mathematical checked sum. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep BuriArm.BuriArmAdds SailCall SailArithmetic SailTarget SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu bv_modu
  bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr bv_or bv_and bv_xor
  bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat bv_add_Z bv_sub_Z bv_mul_Z
  bool_to_bv bv_to_bits.

Require Import SailLegal SailReturnPath.
Require Import BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.
Require Import Link CheckedAdd AddFlag DecimalDigits FrameBytes CallerRead SailReporter
  RuntimeReturn ResultFrame Segment SegmentBind SiteReady SiteWalk ClearValue
  DecimalCursor DecimalCount DecimalLoop DecimalInduction DecimalSelect DecimalEntry
  DecimalFormatted DecimalReturn DecimalObserve DecimalReleaseSteps DecimalReleasePath
  DecimalQuietWrapper.
Require DecimalApplication.

Require Import SailSite DecimalDispatch DecimalSuccess.

Open Scope Z.

Require Import DecimalSuccessDispatch DecimalOverflow DecimalStrings DecimalFailureDispatch.
Require DecimalImage DecimalLoaded DecimalGraduation.

(* The upstream arithmetic and reporter must establish this interface for
   every return, including the saved link, stack and post-reporter RAM. *)
Definition returned_pair x y rs ram :=
  ready_at rs /\ register_lookup __ThisInstrEnc rs = __A64 /\
  register_lookup _PC rs = Ox"0000000000102A48" /\ sp rs = caller_slot /\
  load 8 ram (uint caller_slot) = uint runtime_link /\
  register_lookup R1 rs = error_word (overflow_bit x y) /\
  (if overflow_bit x y then
     decimal_strings ram /\ load 8 ram DecimalImage.slot = DecimalImage.message
   else uint (register_lookup R0 rs) = (x+y) mod 18446744073709551616).

Definition returned_outcome write x y ram status chunks last :=
  (I64 (x+y) /\ status = 0 /\ chunks = cons (decimal_output (x+y)) nil /\
    (exists first, enter_digits last first) /\
    forall first, enter_digits last first ->
      terminates loop_state body_step take_loop
        (finish_zero write (x+y) ram) (first,ram)) \/
  (~ I64 (x+y) /\ status = 1 /\
    chunks = cons DecimalLoaded.prefix (cons DecimalApplication.site nil) /\
    List.concat chunks = DecimalGraduation.diagnostic /\ overflow_report write ram last).

Theorem decimal_returned_pair write x y rs ram :
  I64 x -> I64 y -> DecimalApplication.full_write write -> returned_pair x y rs ram ->
  progresses regstate (cons dispatch nil)
    (returned_outcome write x y ram
      (if overflow_bit x y then 1 else 0)
      (if overflow_bit x y then cons DecimalLoaded.prefix (cons DecimalApplication.site nil)
       else cons (decimal_output (x+y)) nil)) rs.
Proof.
  intros X Y W (R&E&P&SP&Link&Flag&Result).
  assert (D:user_branch rs) by exact (proj1 (proj1 (proj1 R))).
  pose proof (proj1 (flag_correct x y X Y)) as Correct.
  destruct (overflow_bit x y) eqn:Bad.
  - destruct Result as (M&Slot).
    destruct (decimal_failure_dispatch rs D P Flag E R) as (Run&All).
    split;[exact Run|]. intros last Step. right.
    destruct (All _ Step) as (Ready&Enc&Stack&PC).
    split;[apply Correct;reflexivity|]. split;[reflexivity|].
    split;[reflexivity|]. split;[reflexivity|].
    exact (decimal_overflow write ram last W M Ready PC Enc (eq_trans Stack SP) Slot Link).
  - assert (I:I64 (x+y)).
    { destruct (word_cases x y X Y) as [Low|[[Inside _]|High]];[|exact Inside|];
      exfalso; assert (false = true) by (apply Correct;unfold I64,half in *;lia);discriminate. }
    destruct (decimal_success_dispatch write (x+y) rs ram W I D P Flag Result E SP Link R)
      as (t&Run&Eq&Finish).
    split;[now exists t|]. intros last Step. left.
    apply (dispatch_loaded _ false _ D P Flag E) in Step.
    rewrite <- Eq in Step. subst last.
    exact (conj I (conj eq_refl (conj eq_refl Finish))).
Qed.
Print Assumptions decimal_returned_pair.
