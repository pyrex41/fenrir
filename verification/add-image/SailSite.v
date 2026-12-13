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
Require Import SailGuarded SailFetch SailSuccess SailRoute.
Require Image.

Definition page_writes r := cons (Name SEE) (cons r nil).
Definition page0 rs :=
  register_set R0 (Ox"0000000000102000") (register_set SEE 35 (reset rs)).
Definition label0 rs :=
  register_set R0 (Ox"0000000000102B08") (register_set SEE 18 (reset rs)).
Definition page1 rs :=
  register_set R1 (Ox"0000000000108000") (register_set SEE 35 (reset rs)).

Lemma page0_step pc rs s : register_lookup _PC rs = Ox"0000000000102AF4" ->
  (sexec (reset rs) (__DecodeA64 pc (at_body 9)) s tt <-> s = page0 rs).
Proof.
  intro PC. rewrite source_page. unfold page,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Lemma page0_safe pc rs : register_lookup _PC rs = Ox"0000000000102AF4" ->
  exact_writes (reset rs) (__DecodeA64 pc (at_body 9)) (page_writes (Name R0)).
Proof.
  intro PC. rewrite source_page. unfold page,reset,page_writes. repeat check_write.
Qed.
Lemma label_step pc rs s : register_lookup R0 rs = Ox"0000000000102000" ->
  (sexec (reset rs) (__DecodeA64 pc (at_body 10)) s tt <-> s = label0 rs).
Proof.
  intro A. rewrite source_lo. unfold addi,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Lemma label_safe pc rs :
  exact_writes (reset rs) (__DecodeA64 pc (at_body 10)) (page_writes (Name R0)).
Proof.
  rewrite source_lo. unfold addi,reset,page_writes. repeat check_write.
Qed.
Lemma page1_step pc rs s : register_lookup _PC rs = Ox"00000000001039EC" ->
  (sexec (reset rs) (__DecodeA64 pc (at_setter 0)) s tt <-> s = page1 rs).
Proof.
  intro PC. rewrite global_page. unfold page,reset. split.
  - intro H. sx_bwd H. destruct H as [-> _]. reflexivity.
  - intro E. subst s. eapply sexec_eq; [sx_fwd|reflexivity].
Qed.
Lemma page1_safe pc rs : register_lookup _PC rs = Ox"00000000001039EC" ->
  exact_writes (reset rs) (__DecodeA64 pc (at_setter 0)) (page_writes (Name R1)).
Proof.
  intro PC. rewrite global_page. unfold page,reset,page_writes. repeat check_write.
Qed.

Definition direct rs :=
  user_branch rs /\ vec_access_dec (register_lookup FeatureImpl rs) (num_of_Feature FEAT_GCS) = false.
Definition called rs :=
  register_set __BranchTaken true
  (register_set _PC (Ox"00000000001039EC")
  (register_set Branchtypetaken BranchType_DIRCALL
  (register_set R30 (Ox"0000000000102B00") (register_set SEE 68 (reset rs))))).
Definition call_writes := cons (Name SEE) (cons (Name R30) (cons (Name Branchtypetaken)
  (cons (Name _PC) (cons (Name __BranchTaken) nil)))).

Lemma call_safe pc rs :
  direct rs -> register_lookup _PC rs = Ox"0000000000102AFC" ->
  exact_writes (reset rs) (__DecodeA64 pc (at_body 11)) call_writes.
Proof.
  intros ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS) PC.
  rewrite call_setter. unfold reset,call_writes. repeat check_write.
Qed.
Lemma exact_progress A rs (m:Mon A) ws :
  exact_writes rs m ws -> exists s a, sexec rs m s a.
Proof.
  intro H. induction H as [rs a|rs T r ak k ws S [s [a E]]|
                          rs T r ak v k ws S [s [a E]]|rs ty k ws S IH].
  - exists rs,a. constructor.
  - exists s,a. now apply SRead.
  - exists s,a. now apply SWrite.
  - assert (i:choose_type ty) by (cbv [choose_type]; exact inhabitant).
    destruct (IH i) as (s&a&E). exists s,a. eapply SChoose;exact E.
Qed.

Lemma call_step pc rs s :
  direct rs -> register_lookup _PC rs = Ox"0000000000102AFC" ->
  (sexec (reset rs) (__DecodeA64 pc (at_body 11)) s tt <-> s = called rs).
Proof.
  intros D PC.
  assert (U:forall t, sexec (reset rs) (__DecodeA64 pc (at_body 11)) t tt -> t = called rs).
  { intros t. destruct D as ((HF0 & HVHE & HBRBE & HSPE & HPA & HnRW & HEL & HTBI)&GCS).
    rewrite call_setter. unfold reset. intro H. sx_bwd H. destruct H as [-> _]. reflexivity. }
  split; [apply U|]. intro E.
  destruct (exact_progress _ _ _ _ (call_safe pc rs D PC)) as (t&[]&H).
  rewrite E, <- (U _ H). exact H.
Qed.
Print Assumptions exact_progress.
Print Assumptions page0_step.
Print Assumptions page0_safe.
Print Assumptions label_step.
Print Assumptions label_safe.
Print Assumptions page1_step.
Print Assumptions page1_safe.
Print Assumptions call_step.
Print Assumptions call_safe.
