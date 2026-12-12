Require Export Machine Carry Borrow Bounds Lists Order Compare Magnitudes Signed CarryTerm Terms CompareTerms SumTerms TextTerms KernelTerms.
Definition linked := Store [] [] (
  (carry_name, FUser carry_params carry_body) ::
  (borrow_name, FUser borrow_params borrow_body) ::
  (upper_name, FUser upper_params upper_body) ::
  (lower_name, FUser lower_params lower_body) ::
  (fits_name, FUser fits_params fits_body) ::
  (checked_name, FUser checked_params checked_body) ::
  (reverse_name, FUser reverse_params reverse_body) ::
  (rev_aux_name, FUser rev_aux_params rev_aux_body) ::
  (size_name, FUser size_params size_body) ::
  (size_aux_name, FUser size_aux_params size_aux_body) ::
  (msd_name, FUser msd_params msd_body) ::
  (by_size_name, FUser by_size_params by_size_body) ::
  (cmp_name, FUser cmp_params cmp_body) ::
  (drop_name, FUser drop_params drop_body) ::
  (strip_name, FUser strip_params strip_body) ::
  (plus_mag_name, FUser plus_mag_params plus_mag_body) ::
  (minus_mag_name, FUser minus_mag_params minus_mag_body) ::
  (add_name, FUser add_params add_body) ::
  (digit_name, FUser digit_params digit_body) ::
  (norm_name, FUser norm_params norm_body) ::
  (mag_name, FUser mag_params mag_body) ::
  (parse_chars_name, FUser parse_chars_params parse_chars_body) ::
  (parse_name, FUser parse_params parse_body) ::
  (digits_name, FUser digits_params digits_body) ::
  (show_name, FUser show_params show_body) ::
  (arithmetic_name, FUser arithmetic_params arithmetic_body) ::
  (empty_p_name, FUser empty_p_params empty_p_body) ::
  (fail_name, FUser fail_params fail_body) ::
  (list_p_name, FUser list_p_params list_p_body) ::
  (arg_str_name, FUser arg_str_params arg_str_body) ::
  (str_str_name, FUser str_str_params str_str_body) ::
  (app_str_name, FUser app_str_params app_str_body) ::
  (nonempty_name, FUser nonempty_params nonempty_body) ::
  (first_char_name, FUser first_char_params first_char_body) ::
  (explode_name, FUser explode_params explode_body) ::
  (explode_aux_name, FUser explode_aux_params explode_aux_body) ::
  (map_list_name, FUser map_list_params map_list_body) ::
  (map_aux_name, FUser map_aux_params map_aux_body) ::
  map (fun p => (t (prim_name p), FPrim p)) all_prims).
Lemma core p : installed linked p. Proof. destruct p;reflexivity. Qed.
Lemma has_carry : user linked carry_name carry_params carry_body.
Proof. reflexivity. Qed.
Lemma has_borrow : user linked borrow_name borrow_params borrow_body.
Proof. reflexivity. Qed.
Lemma has_upper : user linked upper_name upper_params upper_body.
Proof. reflexivity. Qed.
Lemma has_lower : user linked lower_name lower_params lower_body.
Proof. reflexivity. Qed.
Lemma has_fits : user linked fits_name fits_params fits_body.
Proof. reflexivity. Qed.
Lemma has_checked : user linked checked_name checked_params checked_body.
Proof. reflexivity. Qed.
Lemma has_reverse : user linked reverse_name reverse_params reverse_body.
Proof. reflexivity. Qed.
Lemma has_rev_aux : user linked rev_aux_name rev_aux_params rev_aux_body.
Proof. reflexivity. Qed.
Lemma has_size : user linked size_name size_params size_body.
Proof. reflexivity. Qed.
Lemma has_size_aux : user linked size_aux_name size_aux_params size_aux_body.
Proof. reflexivity. Qed.
Lemma has_msd : user linked msd_name msd_params msd_body.
Proof. reflexivity. Qed.
Lemma has_by_size : user linked by_size_name by_size_params by_size_body.
Proof. reflexivity. Qed.
Lemma has_cmp : user linked cmp_name cmp_params cmp_body.
Proof. reflexivity. Qed.
Lemma has_drop : user linked drop_name drop_params drop_body.
Proof. reflexivity. Qed.
Lemma has_strip : user linked strip_name strip_params strip_body.
Proof. reflexivity. Qed.
Lemma has_plus_mag : user linked plus_mag_name plus_mag_params plus_mag_body.
Proof. reflexivity. Qed.
Lemma has_minus_mag : user linked minus_mag_name minus_mag_params minus_mag_body.
Proof. reflexivity. Qed.
Lemma has_add : user linked add_name add_params add_body.
Proof. reflexivity. Qed.
Lemma has_digit : user linked digit_name digit_params digit_body.
Proof. reflexivity. Qed.
Lemma has_norm : user linked norm_name norm_params norm_body.
Proof. reflexivity. Qed.
Lemma has_mag : user linked mag_name mag_params mag_body.
Proof. reflexivity. Qed.
Lemma has_parse_chars : user linked parse_chars_name parse_chars_params parse_chars_body.
Proof. reflexivity. Qed.
Lemma has_parse : user linked parse_name parse_params parse_body.
Proof. reflexivity. Qed.
Lemma has_digits : user linked digits_name digits_params digits_body.
Proof. reflexivity. Qed.
Lemma has_show : user linked show_name show_params show_body.
Proof. reflexivity. Qed.
Lemma has_arithmetic : user linked arithmetic_name arithmetic_params arithmetic_body.
Proof. reflexivity. Qed.
Lemma has_empty_p : user linked empty_p_name empty_p_params empty_p_body.
Proof. reflexivity. Qed.
Lemma has_fail : user linked fail_name fail_params fail_body.
Proof. reflexivity. Qed.
Lemma has_list_p : user linked list_p_name list_p_params list_p_body.
Proof. reflexivity. Qed.
Lemma has_arg_str : user linked arg_str_name arg_str_params arg_str_body.
Proof. reflexivity. Qed.
Lemma has_str_str : user linked str_str_name str_str_params str_str_body.
Proof. reflexivity. Qed.
Lemma has_app_str : user linked app_str_name app_str_params app_str_body.
Proof. reflexivity. Qed.
Lemma has_nonempty : user linked nonempty_name nonempty_params nonempty_body.
Proof. reflexivity. Qed.
Lemma has_first_char : user linked first_char_name first_char_params first_char_body.
Proof. reflexivity. Qed.
Lemma has_explode : user linked explode_name explode_params explode_body.
Proof. reflexivity. Qed.
Lemma has_explode_aux : user linked explode_aux_name explode_aux_params explode_aux_body.
Proof. reflexivity. Qed.
Lemma has_map_list : user linked map_list_name map_list_params map_list_body.
Proof. reflexivity. Qed.
Lemma has_map_aux : user linked map_aux_name map_aux_params map_aux_body.
Proof. reflexivity. Qed.
Global Opaque linked.
Create HintDb definitions.
#[export] Hint Resolve core has_carry has_borrow has_upper has_lower has_fits has_checked has_reverse has_rev_aux has_size has_size_aux has_msd has_by_size has_cmp has_drop has_strip has_plus_mag has_minus_mag has_add has_digit has_norm has_mag has_parse_chars has_parse has_digits has_show has_arithmetic has_empty_p has_fail has_list_p has_arg_str has_str_str has_app_str has_nonempty has_first_char has_explode has_explode_aux has_map_list has_map_aux : definitions.
