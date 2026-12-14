"""Specialize the PC-sensitive Sail proofs while retaining shared instruction semantics."""
from pathlib import Path
import re

HERE = Path(__file__).resolve().parent


def section(name, start, stop=None):
    text = (HERE / (name + ".v")).read_text()
    begin = text.index(start)
    end = text.index(stop, begin) if stop else len(text)
    return text[begin:end].strip() + "\n"


def relocate(source):
    def shift(match):
        return f'{int(match[0], 16) + 32:016X}'
    source = re.sub(r"0000000000102A(?:D0|D4|D8|DC|E0|E4|E8|EC|F0)", shift, source)
    return source.replace("Image.entry", "DecimalImage.entry")


def body_sources():
    header = section("SailGuarded", "Require Coq.", "Definition decoded")
    target = (
        header +
        "Require Import SailGuarded SailOpening.\nRequire DecimalImage AddFlag.\n" +
        section("SailTarget", "From stdpp.", "Definition user_branch") +
        section("SailTarget", "Definition taken") +
        section("SailSafety", "Lemma dir_safe", "Print Assumptions") +
        "Open Scope Z.\n")
    branch = (
        header + "Require Import SailGuarded DecimalBodyTarget.\nRequire DecimalImage AddFlag.\n" +
        section("SailControls", "Lemma bvc_safe", "Lemma advance_safe") +
        section("SailNext", "Definition two_steps", "Definition ov") +
        section("SailNext", "Definition after_dir", "Ltac simplify_regs") +
        section("SailNext", "Lemma vc_pc") +
        section("SailGuarded", "Lemma branch_reset"))
    invoke = (
        section("SailInvoke", "Require Import SailStdpp", "Definition entry_state") +
        "Require Import SailBranch SailCheckMark SailReturnSafe SailLegal DecimalBodyTarget DecimalBodyBranch.\n"
        "Require DecimalLoaded DecimalImage.\n" +
        section("SailOpening", "Definition first", "Definition next") +
        section("SailFetch", "Definition fetch", "Theorem checked_fetch").replace(
            "Loaded.read_at", "DecimalLoaded.read_at").replace("Z_to_bv", "stdpp.bitvector.definitions.Z_to_bv") +
        section("SailSuccess", "Definition suffix") +
        section("SailInvoke", "Definition entry_state", "Definition invoke") +
        section("SailInvoke", "Lemma save", "Theorem in_range_call") +
        "Print Assumptions normal_return.\n")
    call = (
        section("EndWords", "Require Import SailStdpp", "Lemma end_load_same") +
        "Require Import DecimalWords DecimalFetch.\n" +
        section("EndWords", "Lemma add_call_word") +
        section("AddEntry", "Definition addition_state"))
    call = call.replace("wrapper_word 19", "decimal_word 19")
    call = call.replace("000000000000008C", "00000000000000AC").replace("94000023", "9400002B")
    route = (
        section("SailTrap", "Require Import SailStdpp", "Definition restored") +
        "Require Import SailTrap SailRoute SailCheckMark SailSuccess DecimalFetch.\n" +
        section("SailTrap", "Definition at_report", "Print Assumptions restore_step") +
        section("SailRoute", "Definition back", "Print Assumptions fragment_step") +
        "Print Assumptions route_result.\n")
    route = re.sub(r"\bfragment(_step)?\b", r"decimal_fragment\1", route)
    route = re.sub(r"\bfetched\b", "decimal_fetch", route)
    restore = (
        section("SailOverflow", "Require Import SailStdpp", "Definition over") +
        "Require Import DecimalBodyBranch DecimalBodyInvoke DecimalBodyRoute.\n" +
        section("SailOverflow", "Definition over", "Theorem report_entry") +
        "Print Assumptions at_restore.\n")
    return {"DecimalBodyTarget": relocate(target), "DecimalBodyBranch": relocate(branch),
            "DecimalBodyInvoke": relocate(invoke),
            "DecimalAddCall": relocate(call), "DecimalBodyRoute": relocate(route),
            "DecimalRestore": relocate(restore)}
