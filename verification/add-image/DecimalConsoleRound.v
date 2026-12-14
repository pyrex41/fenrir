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
Require Import Link CheckedAdd AddFlag DecimalDigits DecimalFrame DecimalFormatted
  DecimalSend DecimalWriteRequest DecimalHostReply DecimalSendPayload DecimalReturn
  SiteReady SiteWalk CallerRead SailReporter DecimalLoop DecimalInduction DecimalEntry.
Require DecimalApplication.

Definition console_round write c ram last out chunk :=
  exists w n t, call_write c w /\
    console_reply write ram w t out n chunk /\ console_return t last.

Definition resumed site c last :=
  ready_at last /\ register_lookup __ThisInstrEnc last = __A64 /\
  register_lookup _PC last = resume_pc site /\ sp last = sp c.

Theorem round_exact write site ram payload c :
  DecimalApplication.full_write write ->
  payload_ready ram payload c -> (0 < List.length payload <= 64)%nat ->
  register_lookup R30 c = resume_pc site ->
  (exists last out chunk, console_round write c ram last out chunk) /\
  forall last out chunk, console_round write c ram last out chunk ->
    resumed site c last /\ out = ram /\ chunk = payload.
Proof.
  intros W Ready L Link.
  destruct (send_payload ram payload c Ready L) as ((w&Q)&All).
  assert (Return : forall a t out n chunk, call_write c a ->
    console_reply write ram a t out n chunk ->
    ready_at t /\ register_lookup __ThisInstrEnc t = __A64 /\
    register_lookup _PC t = Ox"0000000000102994" /\
    register_lookup R30 t = resume_pc site /\ sp t = sp c).
  { intros a t out n chunk A Reply.
    destruct (All a A) as ((R&_&_&_&_&_&LR&S)&_&E&_).
    destruct Reply as [k F PC N D Eq B Bound].
    unfold reply_state,pc_next,sp. split; [preserve_ready;exact R|].
    simplify_regs. rewrite PC,LR,Link. exact (conj E (conj eq_refl (conj eq_refl S))). }
  split.
  - destruct (All w Q) as (_&_&_&Sent&_).
    destruct (proj1 (Sent write W)) as (t&Reply).
    destruct (Return _ _ _ _ _ Q Reply) as (R&E&PC&LR&_).
    eexists. exists ram,payload,w,(Z.of_nat (List.length payload)),t.
    split; [exact Q|]. split; [exact Reply|].
    apply (console_return_iff site _ _ (proj1 (proj1 R)) LR PC E). reflexivity.
  - intros last out chunk (a&n&t&A&Reply&Ret).
    destruct (All a A) as (_&_&_&Sent&_).
    destruct (proj2 (Sent write W) _ _ _ _ Reply) as (_&Mem&_&Bytes).
    destruct (Return _ _ _ _ _ A Reply) as (R&E&PC&LR&S).
    apply (console_return_iff site _ _ (proj1 (proj1 R)) LR PC E) in Ret. subst last.
    split;[|exact (conj Mem Bytes)].
    unfold resumed,console_back,reset,clear_branch,sp.
    split; [preserve_ready;exact R|]. simplify_regs. exact (conj E (conj eq_refl S)).
Qed.
Print Assumptions round_exact.
