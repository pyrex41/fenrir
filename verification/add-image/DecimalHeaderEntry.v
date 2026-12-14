(* Continuous decimal overflow header setup.  The three instructions are
   the address materialisation, the 15-byte length, and the console call. *)
Require Import SailStdpp.Base.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep BuriArm.BuriArmAdds SailCall SailArithmetic SailTarget
  SailNext SailRetry SailOpening.
From stdpp.bitvector Require Import definitions tactics.
Import Defs.
Open Scope Z.
Transparent Z_to_bv bv_0 bv_succ bv_pred bv_add bv_sub bv_opp bv_mul bv_divu
  bv_modu bv_divs bv_quots bv_mods bv_rems bv_shiftl bv_shiftr bv_ashiftr
  bv_or bv_and bv_xor bv_not bv_zero_extend bv_sign_extend bv_extract bv_concat
  bv_add_Z bv_sub_Z bv_mul_Z bool_to_bv bv_to_bits.
Require Import SailLegal SailReturnPath.
Require Import BuriArm.BuriArmDecode SailTrap SailFetch SailRoute SailSuccess.
Require Import SailSite DecimalWords DecimalFetch DecimalWrapper.
Require Import DecimalHeaderPointer DecimalHeaderLength DecimalHeaderCall.

Definition decimal_header_buffer rs :=
  pc_next (header_reg (clear_branch rs)).
Definition decimal_header_sized rs :=
  pc_next (marked (clear_branch (decimal_header_buffer rs))
    (Ox"000000000000000F")).
Definition decimal_header_entry rs :=
  decimal_header_call_state (clear_branch (decimal_header_sized rs)).

Definition decimal_header_path rs last :=
  exists s t,
    header_address rs s /\
    header_length s t /\
    decimal_header_call_instr t last.

Theorem decimal_header_entry_iff rs last :
  direct rs -> register_lookup _PC rs = Ox"0000000000102AA4" ->
  register_lookup __ThisInstrEnc rs = __A64 ->
  (decimal_header_path rs last <-> last = decimal_header_entry rs).
Proof.
  intros D P E.
  assert (A:forall s, header_address rs s <-> s = decimal_header_buffer rs).
  { intro s. apply header_address_loaded.
    - exact P.
    - exact E. }
  assert (B:forall t, header_length (decimal_header_buffer rs) t <->
      t = decimal_header_sized rs).
  { intro t. apply header_length_loaded.
    - unfold decimal_header_buffer,header_reg,pc_next,clear_branch,reset.
      simplify_regs. rewrite P. reflexivity.
    - unfold decimal_header_buffer,header_reg,clear_branch,reset,pc_next.
      simplify_regs. exact E. }
  assert (C:forall u, decimal_header_call_instr (decimal_header_sized rs) u <->
      u = decimal_header_entry rs).
  { intro u. apply decimal_header_call_loaded.
    - unfold direct,user_branch,decimal_header_sized,decimal_header_buffer,
        header_reg,marked,clear_branch,reset,pc_next.
      simplify_regs. exact D.
    - unfold decimal_header_sized,decimal_header_buffer,header_reg,marked,
        clear_branch,reset,pc_next.
      simplify_regs. rewrite P. reflexivity.
    - unfold decimal_header_sized,decimal_header_buffer,header_reg,marked,
        clear_branch,reset,pc_next.
      simplify_regs. exact E. }
  split.
  - intros (s&t&H&J&K). apply A in H. subst s.
    apply B in J. subst t. now apply C.
  - intro R. exists (decimal_header_buffer rs),(decimal_header_sized rs).
    split;[apply A;reflexivity|]. split;[apply B;reflexivity|now apply C].
Qed.
Print Assumptions decimal_header_entry_iff.
