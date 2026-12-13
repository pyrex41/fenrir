(* The machine chooses its path. The status is an output. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9.
Require Import SailCall SailOpening SailFetch SailSuccess SailInvoke SailRoute SailOverflow.
Require AddFlag.
Import Defs.
Open Scope Z.

Definition machine rs rc last :=
  (rc = 0 /\ normal_path rs last) \/ (rc = 1 /\ overflow_prefix rs last).

Lemma split_words : at_body 6 <> at_body 3.
Proof. vm_compute. discriminate. Qed.

Lemma exclusive rs a b :
  entry_state rs -> normal_path rs a -> overflow_prefix rs b -> False.
Proof.
  intros H (s&A&u&v&w&x&y&F&_) (t&B&i&j&[G _]&_).
  apply (loaded_prefix _ _ H) in A. apply (loaded_prefix _ _ H) in B.
  subst s t. unfold fetched in F,G. rewrite F in G. apply split_words. exact (f_equal (fun a => match a with Some x => x | None => at_body 6 end) G).
Qed.

Definition agrees x y sp status :=
  let rs := invoke x y sp in
  (exists last, machine rs status last) /\
  forall rc last, machine rs rc last ->
    rc = status /\ register_lookup SP_EL0 last = sp /\
    register_lookup R30 last = Ox"0000000000102A48" /\
    ((rc = 0 /\ register_lookup _PC last = Ox"0000000000102A48" /\
      register_lookup R1 last = Ox"0000000000000000" /\
      sint (register_lookup R0 last) = sint x + sint y) \/
     (rc = 1 /\ register_lookup _PC last = Ox"0000000000102AF0" /\
      register_lookup R1 last = Ox"0000000000000001" /\ fetched last (at_body 8))).

Theorem decision x y sp :
  agrees x y sp (if AddFlag.overflow_bit (sint x) (sint y) then 1 else 0).
Proof.
  unfold agrees. cbv zeta. destruct (entry_possible x y sp) as [H _].
  destruct (AddFlag.overflow_bit (sint x) (sint y)) eqn:F.
  - destruct (report_entry _ _ sp F) as ([z R]&All).
    split; [exists z;right;auto|].
    intros rc last [(->&A)|(->&A)].
    + exfalso. exact (exclusive _ _ _ H A R).
    + destruct (All _ A) as (P&S&V&L&M).
      split; [reflexivity|]. split; [exact S|]. split; [exact L|]. right. auto.
  - destruct (in_range_call _ _ sp F) as ([z R]&All).
    split; [exists z;left;auto|].
    intros rc last [(->&A)|(->&A)].
    + destruct (All _ A) as (P&V&L&S&M).
      split; [reflexivity|]. split; [exact S|]. split; [exact L|]. left. auto.
    + exfalso. exact (exclusive _ _ _ H R A).
Qed.
Print Assumptions split_words.
Print Assumptions exclusive.
Print Assumptions decision.
