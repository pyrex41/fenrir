"""Reuse the generic two-word save at the decimal reporter entry."""
from decimal_body import section


def spill_sources():
    source = (
        section("ParsedSave", "Require Import Link", "Definition reporter_save") +
        "Require Import DecimalFetch DecimalMaterialize DecimalToReporter.\n"
        "Require DecimalImage.\n" +
        section("WrapperOverflow", "Lemma reporter_decode", "Definition overflow_command") +
        section("ReporterWalks", "Lemma reporter_walks") +
        section("ParsedSave", "Definition reporter_save") +
        section("SaveToSite", "Definition location_ready", "Theorem sample_to_site") +
        section("ParsedSite", "Lemma parsed_to_site", "Definition reporter_site"))
    source = source.replace("reporter_ready", "DecimalToReporter.report_start")
    source = source.replace("fetched target", "decimal_fetch target")
    source = source.replace("Image.message", "DecimalImage.message").replace(
        "Image.slot", "DecimalImage.slot")
    for old, new in (("102AF0", "102B10"), ("102AF4", "102B14"), ("102B00", "102B20")):
        source = source.replace("0000000000" + old, "0000000000" + new)
    return {"DecimalSpill": source}


def site_sources():
    header = section("ParsedSave", "Require Import Link", "Definition reporter_save")
    source = (
        header + "Require Import DecimalFetch DecimalMaterialize DecimalToReporter DecimalSpill.\n"
        "Require DecimalImage DecimalLoaded.\n" +
        section("SiteReady", "Lemma ready_location", "Lemma before_location") +
        section("FrameBytes", "Lemma slot_ok", "Definition spill").replace(
            "slot message.", "Image.slot DecimalImage.message.").replace(
            "word_ok,slot,message", "word_ok,Image.slot,DecimalImage.message") +
        section("SiteWrite", "Lemma total_site").replace("  total l", "  TotalEffects.total l") +
        section("SiteDecode", "Theorem store_location") +
        section("SiteExecution", "Definition through_site", "Theorem sample_site_execution") +
        section("ParsedSite", "Definition reporter_site"))
    source = source.replace("reporter_ready", "DecimalToReporter.report_start")
    source = source.replace(" = Image.message", " = DecimalImage.message")
    source = source.replace("bytes Image.slot Image.message", "bytes Image.slot DecimalImage.message")
    source = source.replace("0000000000102AF4", "0000000000102B14")
    source += """
(* The shared word_ok uses the original layout. Check the actual decimal
   segment's permission and zero byte independently at every slot address. *)
Lemma decimal_slot_bytes i : 0 <= i < 8 ->
  DecimalLoaded.load_byte DecimalLoaded.loads (DecimalImage.slot+i) = Some (6,0).
Proof.
  intro H. assert (i = 0 \\/ i = 1 \\/ i = 2 \\/ i = 3 \\/
    i = 4 \\/ i = 5 \\/ i = 6 \\/ i = 7) by lia.
  destruct H0 as [->|[->|[->|[->|[->|[->|[->| ->]]]]]]];vm_compute;reflexivity.
Qed.
Print Assumptions decimal_slot_bytes.
"""
    return {"DecimalStoreSite": source}


def helper_sources():
    header = section("ParsedSave", "Require Import Link", "Definition reporter_save")
    source = (
        header + "Require Import DecimalFetch DecimalMaterialize DecimalResume "
        "DecimalToReporter DecimalSpill DecimalStoreSite.\nRequire DecimalImage.\n" +
        section("HelperReturn", "Definition after_location") +
        section("FrameBytes", "Definition reporter_bytes", "Print Assumptions readback") +
        section("HelperBytes", "Definition through_helper", "Theorem sample_helper") +
        section("ParsedHelper", "Theorem parsed_helper"))
    source = source.replace("reporter_ready", "DecimalToReporter.report_start")
    source = source.replace("fragment (ranged", "decimal_fragment (ranged")
    source = source.replace("fetched ", "decimal_fetch ").replace("unfold fetched,", "unfold decimal_fetch,")
    source = source.replace("updated (fun q => q)", "reporter_bytes")
    source = source.replace("restored_words _ _ _ _ ram L Map", "report_frame _ _ _ ram L")
    source = source.replace("(Lo&Hi&Msg&Other)", "(_&_&_&Lo&Hi&Msg&Other&_)")
    source = source.replace("Image.message", "message").replace("message", "DecimalImage.message")
    for old, new in (("102AF0", "102B10"), ("102AF4", "102B14"), ("102B00", "102B20")):
        source = source.replace("0000000000" + old, "0000000000" + new)
    return {"DecimalHelperReturn": source}


def reload_sources():
    header = section("ParsedSave", "Require Import Link", "Definition reporter_save")
    source = (
        header + "Require Import DecimalFetch DecimalMaterialize DecimalResume "
        "DecimalToReporter DecimalSpill DecimalStoreSite DecimalHelperReturn.\n" +
        section("DecodedReload", "Definition through_reload", "Theorem decoded_reload") +
        section("ParsedReload", "Theorem parsed_reload") +
        section("ReporterReturn", "Definition finish_report", "Lemma message_after_helper"))
    source = source.replace("reporter_ready", "DecimalToReporter.report_start")
    source = source.replace("fragment (ranged", "decimal_fragment (ranged")
    source = source.replace("0000000000102B00", "0000000000102B20")
    source = source.replace("intros ((D&_)&_) P E.", "intros Ready P E. pose proof Ready as ((D&_)&_).")
    source = source.replace("    register_lookup _PC last =", """    ready_at last /\\ register_lookup __ThisInstrEnc last = __A64 /\\
    register_lookup _PC last =""")
    source = source.replace("  simplify_regs. now repeat split.", """  split;[preserve_ready;exact Ready|].
  simplify_regs. split;[exact E|]. now repeat split.""")
    return {"DecimalReload": source}
