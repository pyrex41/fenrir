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

Definition write_path write rs ram last out chunk :=
  exists w n t, console_request_path rs w /\
    console_reply write ram w t out n chunk /\ console_return t last.

Theorem write_exact write z initial rs ram :
  DecimalApplication.full_write write -> I64 z -> send_ready z initial (rs,ram) ->
  (exists last out chunk, write_path write rs ram last out chunk) /\
  forall last out chunk, write_path write rs ram last out chunk ->
    ready_at last /\ register_lookup __ThisInstrEnc last = __A64 /\
    register_lookup _PC last = resume_pc Number /\
    uint (sp last) = uint caller_slot - 32 /\ out = ram /\ chunk = decimal_output z.
Proof.
  intros W I Ready.
  destruct (request_exact z initial rs ram I Ready) as ((w&Request)&All).
  assert (Return : forall a t out n chunk, console_request_path rs a ->
    console_reply write ram a t out n chunk ->
    ready_at t /\ register_lookup __ThisInstrEnc t = __A64 /\
    register_lookup _PC t = Ox"0000000000102994" /\
    register_lookup R30 t = resume_pc Number /\ uint (sp t) = uint caller_slot - 32).
  { intros a t out n chunk Q Reply.
    destruct (All a Q) as (R&E&LR&S&_).
    destruct Reply as [k F PC N D Eq B L].
    unfold reply_state,pc_next,sp. split; [preserve_ready;exact R|].
    simplify_regs. rewrite PC. exact (conj E (conj eq_refl (conj LR S))). }
  split.
  - destruct (All w Request) as (_&_&_&_&_&Sent&_).
    destruct (proj1 (Sent write W)) as (t&Reply).
    destruct (Return _ _ _ _ _ Request Reply) as (R&E&PC&LR&_).
    eexists. exists ram,(decimal_output z),w,(Z.of_nat (List.length (decimal_output z))),t.
    split; [exact Request|]. split; [exact Reply|].
    apply (console_return_iff Number _ _ (proj1 (proj1 R)) LR PC E). reflexivity.
  - intros last out chunk (a&n&t&Q&Reply&Ret).
    destruct (All a Q) as (_&_&_&_&_&Sent&_).
    destruct (proj2 (Sent write W) _ _ _ _ Reply) as (_&Mem&_&Bytes).
    destruct (Return _ _ _ _ _ Q Reply) as (R&E&PC&LR&S).
    apply (console_return_iff Number _ _ (proj1 (proj1 R)) LR PC E) in Ret. subst last.
    unfold console_back,reset,clear_branch,sp.
    split; [preserve_ready;exact R|]. simplify_regs.
    exact (conj E (conj eq_refl (conj S (conj Mem Bytes)))).
Qed.
Print Assumptions write_exact.
