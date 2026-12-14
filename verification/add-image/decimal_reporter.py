"""Specialize the location helper and its return to the decimal ELF."""
import re

from decimal_body import section


def reporter_sources():
    """Only body word 10 changes encoding. The surrounding instructions move."""
    site = (
        section("SailSite", "Require Import SailStdpp", "Definition page_writes") +
        "Require Import SailSite DecimalFetch BuriArm.BuriArmDecode.\nRequire DecimalImage.\n"
        "Definition location_word : mword 32 := Z_to_bv 32 (List.nth 10 DecimalImage.body 0).\n" +
        section("SailCall", "Theorem source_lo", "Theorem call_setter").replace(
            "unfold at_body.", 'replace location_word with (Ox"912CA000" : mword 32) by reflexivity.') +
        section("SailSite", "Definition label0", "Definition page1") +
        section("SailSite", "Lemma page0_step", "Definition direct") +
        section("SailSite", "Definition called", "Definition call_writes") +
        section("SailSite", "Lemma call_safe", "Lemma exact_progress") +
        section("SailSite", "Lemma call_step") +
        section("SailLocation", "Definition materialize"))
    site = site.replace("(at_body 10)", "location_word").replace(
        "0000000000000B08", "0000000000000B28")
    resume = (section("SailLinkReturn", "Require Import SailStdpp") +
              "Require Import DecimalFetch.\n" + section("SailResume", "Lemma helper_fragment"))
    sources = {}
    for name, source in (("DecimalMaterialize", site), ("DecimalResume", resume)):
        source = re.sub(r"\bfragment(_step)?\b", r"decimal_fragment\1", source)
        source = re.sub(r"\bfetched\b", "decimal_fetch", source)
        source = re.sub(r"\bImage\.", "DecimalImage.", source)
        source = re.sub(r"000000000010(?:2AF[4C]|2B0[048]|39(?:EC|F[04]))",
                        lambda m: f"{int(m[0], 16) + 32:016X}", source)
        sources[name] = source
    return sources
