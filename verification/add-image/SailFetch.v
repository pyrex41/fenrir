(* Fetches from the immutable PT_LOAD view. The real MMU and instruction
   cache are outside this lemma. *)
Require Import SailStdpp.Base.
From stdpp.bitvector Require Import definitions.
Require Import armv9_types armv9 BuriArm.BuriArmSeq BuriArm.BuriArmPC.
Require Import SailStep SailDecode SailCall SailBranch SailNext SailRetry SailHandler SailCycle SailGuarded SailOpening.
Require Loaded.
Import Defs.
Open Scope Z.

Definition fetch pc := option_map (Z_to_bv 32) (Loaded.read_at 5 pc 4).
Definition fetched rs instr := fetch (uint (register_lookup _PC rs)) = Some instr.

Lemma bytes :
  fetch Image.entry = Some (at_body 0) /\
  fetch (Image.entry+4) = Some fen_word /\
  fetch (Image.entry+8) = Some vc_word.
Proof. vm_compute. repeat split. Qed.

Definition loaded_opening rs last :=
  exists s t u v,
    fetched rs (at_body 0) /\ first rs s /\
    fetched s fen_word /\ decoded s fen_word t /\ increment t u /\
    fetched u vc_word /\ decoded u vc_word v /\ increment v last.

Theorem checked_fetch x y sp last :
  loaded_opening (start x y sp) last <-> opening (start x y sp) last.
Proof.
  split.
  - intros (s&t&u&v&_&A&_&B&C&_&D&E).
    exists s. split; [exact A|]. exists t,u,v. auto.
  - intros (s&A&t&u&v&B&C&D&E).
    exists s,t,u,v. destruct bytes as (M&Plus&Branch).
    assert (N:s = next (start x y sp)) by (apply first_step;assumption).
    assert (P:register_lookup _PC s = Ox"0000000000102AD4").
    { rewrite N. unfold next,pc_next,snapped,reset,start. simplify_regs. reflexivity. }
    assert (J:live s).
    { rewrite N. unfold live,next,pc_next,snapped,reset. simplify_regs. apply running_start. }
    assert (F:register_lookup __ThisInstrEnc s = __A64).
    { rewrite N. unfold next,pc_next,snapped,reset,start,SailWitness.inputs. simplify_regs. reflexivity. }
    assert (G:register_lookup __BranchTaken s = false).
    { rewrite N. unfold next,pc_next,snapped,reset,start,SailWitness.inputs. simplify_regs. reflexivity. }
    split; [unfold fetched,start;simplify_regs;exact M|].
    split; [exact A|]. split; [unfold fetched;rewrite P;exact Plus|].
    split; [exact B|]. split; [exact C|]. split; [|auto].
    destruct B as [_ T]. apply (proj2 (running_add s J)) in T. destruct T as [-> _].
    apply move_pc in C.
    + unfold fetched. rewrite C. unfold pc_after,final_regs,reset.
      simplify_regs. rewrite G. cbn [negb]. unfold pc_next. simplify_regs.
      rewrite P. exact Branch.
    + unfold final_regs,reset. simplify_regs. exact F.
Qed.
Print Assumptions bytes.
Print Assumptions checked_fetch.
