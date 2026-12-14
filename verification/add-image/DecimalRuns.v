(* A single legal branch of the Sail tree, independent of any postcondition.
   The RAM contract supplies successful replies at the requested physical
   address. It does not settle which addresses the program may access. *)
Require Import SailStdpp.Base armv9_types armv9 BuriArm.BuriArmSeq.
Require Import Link FrameBytes SailLegal DecimalMust.
From stdpp.bitvector Require Import definitions.
Import Defs.
Open Scope Z.

Inductive ram_run {A} : regstate -> memory -> Mon A -> regstate -> memory -> A -> Prop :=
| Done rs m v : ram_run rs m (Interface.Ret v) rs m v
| Get rs m T (r:register T) ak k t out v :
    ram_run rs m (k (register_lookup r rs)) t out v ->
    ram_run rs m (Interface.Next (Interface.RegRead r ak) k) t out v
| Put rs m T (r:register T) ak x k t out v :
    ram_run (register_set r x rs) m (k tt) t out v ->
    ram_run rs m (Interface.Next (Interface.RegWrite r ak x) k) t out v
| Pick rs m ty k x t out v :
    choose_prop ty x -> ram_run rs m (k x) t out v ->
    ram_run rs m (Interface.Next (Interface.Choose ty) k) t out v
| ReadRAM rs m n (r:Interface.ReadReq.t n) k (w:bv (8*n)) b t out v :
    load (N.to_nat n) m (uint (Interface.ReadReq.pa r : mword 56)) = bv_unsigned w ->
    ram_run rs m (k (inl (w,b))) t out v ->
    ram_run rs m (Interface.Next (Interface.MemRead n r) k) t out v
| WriteRAM rs m n (r:Interface.WriteReq.t n) k b t out v :
    ram_run rs (store (N.to_nat n) m (uint (Interface.WriteReq.pa r : mword 56))
      (bv_unsigned (Interface.WriteReq.value r))) (k (inl b)) t out v ->
    ram_run rs m (Interface.Next (Interface.MemWrite n r) k) t out v.

Lemma ram_sound A rs m (op:Mon A) t out v :
  ram_run rs m op t out v -> sexec rs op t v.
Proof.
  induction 1.
  - constructor.
  - now apply SRead.
  - now apply SWrite.
  - eapply SChoose; eassumption.
  - eapply SOther;[reflexivity|eassumption].
  - eapply SOther;[reflexivity|eassumption].
Qed.

Lemma must_all A rs m (op:Mon A) t out v post :
  ram_run rs m op t out v -> must op rs m post -> post t out v.
Proof.
  induction 1;cbn [must response];intro M.
  - exact M.
  - now apply IHram_run.
  - now apply IHram_run.
  - apply IHram_run. exact (proj2 M x H).
  - apply IHram_run. exact (proj2 M w b H).
  - apply IHram_run. exact (M b).
Qed.

Lemma must_inhabited A (op:Mon A) rs m post :
  must op rs m post -> exists t out v, ram_run rs m op t out v.
Proof.
  revert rs m. induction op as [v|T oc k IH]; intros rs m H.
  - exists rs,m,v. constructor.
  - destruct oc;cbn [must response] in H;try contradiction.
    + destruct (IH _ _ _ H) as (t&o&v&R). exists t,o,v. now apply Get.
    + destruct (IH _ _ _ H) as (t&o&v&R). exists t,o,v. now apply Put.
    + destruct H as ((w&W)&All).
      destruct (IH _ _ _ (All w None W)) as (t&o&v&R).
      exists t,o,v. eapply ReadRAM;[exact W|exact R].
    + destruct (IH _ _ _ (H None)) as (t&o&v&R).
      exists t,o,v. eapply WriteRAM;exact R.
    + destruct H as ((w&W)&All).
      destruct (IH _ _ _ (All w W)) as (t&o&v&R).
      exists t,o,v. eapply Pick;[exact W|exact R].
Qed.
Print Assumptions must_all.
Print Assumptions must_inhabited.
Print Assumptions ram_sound.

Theorem all_ram_traces A (op:Mon A) rs m post :
  must op rs m post ->
  (exists t out v, ram_run rs m op t out v) /\
  forall t out v, ram_run rs m op t out v ->
    post t out v /\ exists evs, Interface.iTrace_match op (evs, inl v) /\
       Interface.pure_iTrace_aux evs /\ seq_ok rs evs t.
Proof.
  intro H. split;[exact (must_inhabited A op rs m post H)|].
  intros t out v R. split;[eapply must_all;[exact R|exact H]|].
  apply sexec_sound. eapply ram_sound;exact R.
Qed.
Print Assumptions all_ram_traces.
