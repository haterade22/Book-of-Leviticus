#!/usr/bin/env python3
"""PvP scorecard: did we move toward killing him before he killed us, and what did each choice cost and buy?

    python -B tools/pvp_scorecard.py <log> [<log> ...]   # the scorecard of each fight log
    python -B tools/pvp_scorecard.py <log> --events      # also every event, in time order
    python -B tools/pvp_scorecard.py --all               # score every log in kb/raw/logs/ours, update the CSV
    python -B tools/pvp_scorecard.py <log> --append      # score these logs and update the CSV (the import hook)
    python -B tools/pvp_scorecard.py --trend             # the CSV per our class and per opponent
    python -B tools/pvp_scorecard.py --measures          # the definition of every measure
    python -B tools/pvp_scorecard.py <log> --json

TIMING FIRST (the maintainer, 2026-12-16: "EVERYTHING is about TIMING and we need to adjust our offense and
defence live to it"; limb damage and afflictions weigh more than health). The main view is a timeline:
his rhythm and clocks, our round clock, the WINDOWS after he spends a cure channel, and each defensive
action scored by how it shifted his rhythm. Totals come after, health last.

The log is read by tools/opponent_model.py (parse_log, the cure learner, the action accounting); this
tool adds the timelines and the measures. Every measure is defined once, in MEASURES. A value the log
cannot give prints "not measured", never 0. The CSV lives outside git (DATA_DIR), one row per fight.
"""
import argparse
import bisect
import csv
import datetime
import glob
import json
import os
import re
import statistics
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opponent_model as om  # noqa: E402

TOOL_VERSION = "1"
NM = "not measured"
OURS_DIR = os.path.join(om.ROOT, "kb", "raw", "logs", "ours")
DEFAULT_DATA_DIR = "D:/LEVI-Data/.pvp"
DATA_DIR = os.environ.get("LEVI_PVP_DIR", DEFAULT_DATA_DIR)
CSV_NAME = "scorecard.csv"
P_REBOUND_HOLD = os.path.join(om.ROOT, "src_new", "scripts", "levi_ataxia", "levi", "ataxia", "deffing", "006_Rebound_Hold.lua")

WINDOW_AFTER = 10.0          # s after a defensive action in which his rhythm is read
CONTROL_NOTE = "control = the same reading taken at each of our own rounds in the same fight"
CRIT_FOLLOW = 10.0           # s after entering 'one piece from a lock' in which the lock must complete to count
GAP_STEP = 0.05              # s, the slice of an offense gap that gets one cause
FAST_CURE = 0.5              # s, a landing cured this fast was wasted (the maintainer)

# Our prompt words, worst to best (every word seen in kb/raw/logs/ours, 2026-12-16).
MANA_LEVELS = ["Very Low", "Low", "Medium", "High", "Full"]
HEALTH_LEVELS = ["Dead", "Dying", "Maimed", "Wounded", "Healthy", "Full"]
# The danger line of the mana counterfactual: sip health only below it. "Healthy" and "Full" are the two
# words that the log shows before every one of his finishing sequences began (none of our deaths starts from
# them in one packet: his largest packet in our 2026-12-16 Runewarden log is two blades of about 510 each), so a health
# sip taken at Healthy or Full is the one that could have been a mana sip. The words' percentages are not
# in kb (a gap), so the line is a prompt word, not a number.
DANGER_LINE = "Wounded"

# Afflictions that stop our attack (afflictions.json descriptions: paralysis "preventing active physical
# movements", webbed "restrictive on any actions", bound "little you can do", transfixation "prevents many
# actions", sleeping "can do little", impalement "restricts movement"/"restricts action").
OUR_STOPPERS_OTHER = ("webbed", "entangled", "bound", "transfixation", "sleeping", "impaled", "daeggerimpale", "stun")

# The game's refusals of a command (not the balance/equilibrium answers, which queue the command).
REFUSALS = [
    r"^You must be standing first\.$",
    r"^You cannot take to the skies while paralysed\.$",
    r"^You are paralysed and unable to do that\.$",
    r"^You are paralysed and cannot do that\.$",
    r"^Your state of paralysis prevents you from doing that\.$",
    r"^Frustratingly, your body won't respond to your call to action\.$",
    r"^Both of your legs must be free and unhindered to do that\.$",
]
REFUSAL_RE = [re.compile(p) for p in REFUSALS]
RUNNING_RE = re.compile(r"^\[System\]: Running queued \w+ command: (.+)$")
DEFENCE_CMD_RE = re.compile(r"^(?:touch shield|parry\b|fly\b|tumble\b|smoke (?:malachite|skullcap)|outr \w+ ;?)", re.I)
EXITS_RE = re.compile(r"^You see (?:exits leading|a single exit leading) ")
EQ_USED_RE = re.compile(r"^Equilibrium used: ([\d.]+)s\.$")
BAL_USED_RE = re.compile(r"^Balance used: ([\d.]+)s\.$")
SHIELD_UP_RE = re.compile(r"^You touch the tattoo and a nearly invisible magical shield forms around you\.$")
PARRY_RE = re.compile(r"^You will now attempt to parry attacks to your (.+)\.$")
PARRIED_RE = re.compile(r"^You parry the attack with a deft manoeuvre\.$")
TUMBLE_BEGIN_RE = re.compile(r"^You begin to tumble agilely to the (\w+)\.$")
TUMBLE_OUT_RE = re.compile(r"^You tumble out of the room\.$")
FLY_RE = re.compile(r"^.*\bcarries you up into the skies\.$|^You (?:fly|soar) up(?:wards)? into the skies\.$")
REB_SMOKE_RE = re.compile(r"^You take a long drag of (?:malachite|skullcap) off your pipe\.$")
LUNGS_RE = re.compile(r"^Your lungs have recovered enough to smoke another mineral or plant\.$")
SELF_DROP_RE = re.compile(r"^Your aura of weapons rebounding disappears\.$")
HEALTH_LOST_RE = re.compile(r"^Health lost: (\d+) \(([^)]*)\)\.$")
BLEED_RE = re.compile(r"^You bleed (\d+) health\.$")
SIP_RE = re.compile(r"^\[Curing\]: SIP (HEALTH|MANA)$")
FOCUS_RE = re.compile(r"^\[Curing\]: FOCUS")
STOP_RE = re.compile(r"^# stopped: (.*?) \| (\d+) rows \| ([\d.]+) s")

# Our defensive actions, scored as events (the maintainer, 2026-12-16).
DEFENCE_KINDS = {
    "shield": "magical shield: +def shield, cost = the game's 'Equilibrium used' line",
    "rebounding": "aura of rebounding: +def rebounding; the smoke that raised it costs a smoke balance",
    "parry": "a parry change: 'You will now attempt to parry attacks to your <limb>.'",
    "move": "we left the room: tumble out, fly up, or a room without him after a walk",
}

# --------------------------------------------------------------------------------------------------
# The measures: ONE living registry. Each entry: id, name, unit, formula, source rows, added, reason, asked by.
#
# HOW TO ADD A MEASURE. After each fight analysis, every correction the maintainer makes becomes a measure here
# or a row of PROPOSED. (1) Write its reason below (or reuse one), (2) add an _m(...) row with today's date and
# who asked, (3) compute v["<id>"] in score_fight (None when the log cannot give it: it prints "not measured"),
# (4) add a test in tools/test_pvp_scorecard.py that fails without it. The tests fail when a registry row is not
# computed or a computed value has no row. A measure that cannot be built yet goes into PROPOSED with what it needs.
# --------------------------------------------------------------------------------------------------
ASKED = "the maintainer, 2026-12-16 (via the coordinator)"
W_SCORE = "the scoreline: who won, and how long it took"
W_UPTIME = "offense uptime: rounds sent against rounds possible at our clock, and why each gap happened"
W_WASTE = "curses or venoms wasted: cured within 0.5 s, landed on an affliction already on, or sent into a ready cure"
W_TIMING = "'EVERYTHING is about TIMING': his rhythm and clocks, and the windows after he spends a cure channel"
W_LOCK = "lock pieces on him over time, our time at each lock, and the critical points (one piece from a lock)"
W_LOCKED = "his time spent locking us, and his critical points on us"
W_CURES = "his cure use per channel"
W_DEFENCE = ("he touches the shield on purpose, to slow the opponent's offense and break his timing: each defensive "
             "action is an EVENT, its offense cost against what it denied, scored by timing first; a refused or useless one is WASTED")
W_REB = "attacking costs our rebounding (an accepted cost): measure the aura seconds lost, what it still forced, and the smoke it takes"
W_HOLD = "REBOUND HOLD counterfactual: what holding our round for the aura would have given (006_Rebound_Hold.lua, off in this fight)"
W_MANA = "mana as a lock piece: his kena rune gives impatience at low mana; sip mana instead of health above a danger line?"
W_FALCON = "disloyalty: what his falcon does to us per minute, so what turning it would give per second of uptime"
W_DAMAGE = "damage dealt and taken by source, his falcon apart; limb damage and afflictions weigh more than health, so health is last"
ASKED_PARRY = "the maintainer, 2026-12-16"
W_PREP = ("'His goal is to prep my limbs to one hit of breaking it; ours should be to delay that as long as possible': "
          "his prep progress over time, hits-to-break per limb (self_limb_tracking/002 ataxia_selfHitsToBreak)")
W_PARRY = "parry success: our 'You parry' lines, or his blade landing on the parried limb, and why it landed"
W_BYPASS = ("'or stick nausea so it bypasses our parry (some classes have a parry bypass mechanic)': hits that beat the "
            "parry by a bypass, and our nausea uptime then")
W_RESPONSE = ("'his system will see that he was parried and switch ... and then they will rotate': his response to a "
              "parry (and to a landed hit): the next aimed swing goes to the same limb, the mirror limb or another one")


def _m(mid, name, unit, formula, source, why, added="2026-12-16", asked=ASKED):
    return {"id": mid, "name": name, "unit": unit, "formula": formula, "source": source,
            "added": added, "reason": why, "asked_by": asked}


MEASURES = [
    _m("outcome", "Outcome", "word", "win if the stop row says 'we killed', loss if 'we died', else 'no result (<why>)'", "# stopped:", why=W_SCORE),
    _m("duration_s", "Duration", "s", "last row time - first row time", "all rows", why=W_SCORE),
    _m("rounds_sent", "Our rounds", "count", "our landing actions (the delivery's cast times: Apostate curse pairs, Serpent dirk pricks)", "| our landing lines", why=W_UPTIME),
    _m("round_clock_s", "Our round clock", "s", "median gap between our rounds, gaps <= 4 s (OURS, this fight; the class's pooled clock with --all)", "| our landing lines", why=W_UPTIME),
    _m("rounds_possible", "Rounds possible", "count", "seconds he was in the room / round clock", "| presence lines, our landing lines", why=W_UPTIME),
    _m("offense_uptime", "Offense uptime", "ratio", "rounds sent / rounds possible", "derived", why=W_UPTIME),
    _m("gap_no_target_s", "Gap: no target", "s", "gap seconds (beyond one clock after a round) while he was not in our room", "| leaves/arrives, room lines", why=W_UPTIME),
    _m("gap_prone_s", "Gap: we were prone", "s", "gap seconds with prone on us", "+aff/-aff prone", why=W_UPTIME),
    _m("gap_paralysis_s", "Gap: we were paralysed", "s", "gap seconds with paralysis on us", "+aff/-aff paralysis", why=W_UPTIME),
    _m("gap_other_aff_s", "Gap: other stopping affliction", "s", "gap seconds with one of OUR_STOPPERS_OTHER on us", "+aff/-aff", why=W_UPTIME),
    _m("gap_defence_s", "Gap: balance/eq spent on defence", "s", "gap seconds inside the cost window of one of our defensive actions", "| Equilibrium/Balance used after a defence", why=W_UPTIME),
    _m("gap_baleq_s", "Gap: balance/eq down, other", "s", "gap seconds with the prompt showing no balance (x) or no equilibrium (e)", "P flags", why=W_UPTIME),
    _m("gap_free_s", "Gap: free and not sent", "s", "gap seconds with him here, nothing stopping us and balance and equilibrium up", "derived", why=W_UPTIME),
    _m("landings", "Our landings", "count", "afflictions our landing lines gave him (curseward excluded)", "| our landing lines", why=W_WASTE),
    _m("wasted_on", "Wasted: already on", "count", "landings on an affliction the learner held as certainly on", "learner", why=W_WASTE),
    _m("wasted_fast", "Wasted: cured fast", "count", f"landings he cured within {FAST_CURE} s (learner lives)", "learner", why=W_WASTE),
    _m("wasted_ready", "Wasted: sent into a ready cure", "count",
       "landings while a channel that cures it was ready (his last use + his smallest gap this fight, else the kb clock) and not "
       "blocked on him (eat/anorexia, smoke/asthma, apply/slickness, focus/impatience, a class cure's blocker); tree excluded",
       "learner uses + belief", why=W_WASTE),
    _m("wasted_ready_cost_s", "...offense it cost", "s", "wasted_ready x our round clock / afflictions per round", "derived", why=W_WASTE),
    _m("in_window", "Landings in his window", "count", "landings whose main cure channel (eat, smoke, apply or focus) he had spent within that channel's clock", "learner uses + clocks", why=W_TIMING),
    _m("in_full_window", "Landings in a full window", "count", "landings where every channel he used in the fight that cures it was spent", "learner uses + clocks", why=W_TIMING),
    _m("out_window", "Landings outside", "count", "landings - in_window", "derived", why=W_TIMING),
    _m("his_pieces_mean", "Lock pieces on him (mean)", "pieces", "time-weighted mean of asthma/anorexia/slickness/impatience/paralysis held on him (learner: on or maybe)", "learner", why=W_LOCK),
    _m("his_softlock_s", "Softlock on him", "s", "seconds he held asthma+anorexia+slickness (learner)", "learner", why=W_LOCK),
    _m("his_hardlock_s", "Hardlock on him", "s", "softlock + impatience (learner)", "learner", why=W_LOCK),
    _m("his_truelock_s", "Truelock on him", "s", "hardlock + paralysis (learner)", "learner", why=W_LOCK),
    _m("his_softlock_s_tracker", "Softlock on him (our tracker)", "s", "the same from +tar/-tar rows, a cross-check", "+tar/-tar", why=W_LOCK),
    _m("our_pieces_mean", "Lock pieces on us (mean)", "pieces", "time-weighted mean of the five lock afflictions on us", "+aff/-aff", why=W_LOCKED),
    _m("our_softlock_s", "His softlock on us", "s", "seconds we held asthma+anorexia+slickness", "+aff/-aff", why=W_LOCKED),
    _m("our_hardlock_s", "His hardlock on us", "s", "softlock + impatience on us", "+aff/-aff", why=W_LOCKED),
    _m("our_truelock_s", "His truelock on us", "s", "hardlock + paralysis on us", "+aff/-aff", why=W_LOCKED),
    _m("crit_his", "Critical points on him", "count", "entries into 'one piece from a lock' on him (a new entry when the lock it is one piece from changes)", "learner", why=W_LOCK),
    _m("crit_his_done", "...converted by us", "count", f"of those, the next lock reached within {CRIT_FOLLOW:g} s", "learner", why=W_LOCK),
    _m("crit_ours", "Critical points on us", "count", "entries into 'one piece from a lock' on us (a new entry when the lock it is one piece from changes)", "+aff/-aff", why=W_LOCKED),
    _m("crit_ours_done", "...converted by him", "count", f"of those, the next lock reached within {CRIT_FOLLOW:g} s", "+aff/-aff", why=W_LOCKED),
    _m("his_attack_gap_s", "His attack rhythm", "s", "median gap between his attack packets, gaps <= 6 s (opponent_model)", "| his attack lines", why=W_TIMING),
    _m("his_eat_clock_s", "His eat clock", "s", "median gap between his eats while he had something to eat for (learner busy gaps), else all gaps <= 60 s", "| his eat lines", why=W_TIMING),
    _m("his_cures", "His cures", "count", "his cure lines, every channel (per channel in the report)", "| his cure lines", why=W_CURES),
    _m("def_events", "Defensive actions", "count", "shield, rebounding, parry change, move events", "see DEFENCE_KINDS", why=W_DEFENCE),
    _m("def_offense_cost_s", "Offense time our defences cost", "s", "per event: seconds of its eq/balance cost in which the prompt showed the other one up", "| ...used, P flags", why=W_DEFENCE),
    _m("def_attack_shift_s", "His next attack after a defence", "s", "median over events taken with him in the room of (his next attack - max(event, his last attack + his median gap))", "| his attack lines", why=W_DEFENCE),
    _m("ctl_attack_shift_s", "The same at our rounds (control)", "s", "the same reading at each of our rounds", "| his attack lines", why=W_DEFENCE),
    _m("shield_attack_shift_s", "...after our shield", "s", "def_attack_shift_s for shield events only (him in the room)", "| his attack lines", why=W_DEFENCE),
    _m("def_eat_shift_s", "His next eat after a defence", "s", "median over events with him in the room of (his next eat - max(event, his last eat + his eat clock))", "| his eat lines", why=W_DEFENCE),
    _m("def_denied_blades", "Blades our defences took", "count", "his blades razing/stripping/rebounding off a defence or parried", "opponent_model denied", why=W_DEFENCE),
    _m("def_denied_lock", "Lock pieces held off", "pieces", "blades denied x lock afflictions per landed blade", "opponent_model per_blade", why=W_DEFENCE),
    _m("def_denied_limb_pct", "Limb damage held off", "%", "blades denied x limb % per landed blade", "opponent_model per_blade", why=W_DEFENCE),
    _m("def_refused", "Defences refused", "count", "game refusals answering a defensive command (REFUSALS)", "| refusal lines", why=W_DEFENCE),
    _m("def_no_help", "Defences that could not help", "count", "raised while he was not in the room and took no blade, or a shield our own round took before he struck", "derived", why=W_DEFENCE),
    _m("refused_other", "Other refusals", "count", "refusals answering an offensive or an unknown command", "| refusal lines", why=W_DEFENCE),
    _m("reb_self_drops", "Rebounding lost to our own act", "count", "'Your aura of weapons rebounding disappears.' rows", "| self-drop line", why=W_REB),
    _m("reb_lost_s", "Aura seconds lost to our act", "s", "per self-drop: time until the aura is back (or the fight ends)", "+def rebounding", why=W_REB),
    _m("reb_razes", "Razes of our aura", "count", "his blades that razed the aura (each a whole blade)", "| raze line", why=W_REB),
    _m("reb_rebounds", "Rebounds", "count", "his attacks that rebounded off the aura", "| rebound line", why=W_REB),
    _m("reb_smoke_s", "Smoke balance on rebounding", "s", "per rebounding smoke: time to 'Your lungs have recovered'", "| smoke lines", why=W_REB),
    _m("reb_smoke_blocked_s", "Smoke cures it displaced", "aff-s", "per rebounding smoke: seconds x smoke-curable afflictions on us inside its smoke balance", "+aff/-aff", why=W_REB),
    _m("hold_net_blades", "Rebound hold (model)", "blades", "blades denied by the 'hold while the aura is up' model per round lost (see REBOUND HOLD)", "model", why=W_HOLD),
    _m("mana_low_s", "Our mana at Low or Very Low", "s", "prompt seconds with M: Low or Very Low", "P mana word", why=W_MANA),
    _m("mana_low_s_cf", "...if health sips above the line were mana sips", "s", "the same in the mana counterfactual (MODEL)", "model", why=W_MANA),
    _m("kena_fires", "His kena runes", "count", "'The kena rune flashes bright upon ...' rows (kena: impatience at <= 40% mana, .claude/classes/runewarden.md)", "| rune lines", why=W_MANA),
    _m("kena_avoided_cf", "...that the counterfactual avoids", "count", "kena fires at a time the counterfactual mana is Medium or better (MODEL)", "model", why=W_MANA),
    _m("falcon_dmg_per_min", "His falcon damage", "health/min", "health lost under a falcon line, per minute", "| falcon lines", why=W_FALCON),
    _m("falcon_lines_per_min", "His falcon lines", "lines/min", "falcon lines that reached us, per minute", "| falcon lines", why=W_FALCON),
    _m("dmg_his", "Damage taken: his blades", "health", "Health lost under his attack lines (opponent_model)", "| Health lost", why=W_DAMAGE),
    _m("dmg_falcon", "Damage taken: falcon", "health", "Health lost under a falcon line", "| Health lost", why=W_DAMAGE),
    _m("dmg_other_creature", "Damage taken: other creatures", "health", "Health lost under another 'A/An ...' line", "| Health lost", why=W_DAMAGE),
    _m("dmg_bleed", "Damage taken: bleeding", "health", "'You bleed N health.' rows", "| bleed lines", why=W_DAMAGE),
    _m("dmg_unattributed", "Damage taken: other", "health", "all Health lost - the above", "| Health lost", why=W_DAMAGE),
    _m("dmg_dealt", "Damage dealt", "health", "no row of ours shows his health or our damage to him", "none", why=W_DAMAGE),
    _m("his_mana", "His mana", "word", "no row shows his mana", "none", why=W_DAMAGE),
    # --- limb prep, parry, bypass and his response (the maintainer, 2026-12-16; tools/parry_sim.py) ---
    _m("limb_hits", "His landed limb hits", "count", "his perceive lines 'you perceive that he has dealt N% damage to your <limb>'", "| perceive lines", why=W_PREP, asked=ASKED_PARRY),
    _m("limb_hit_pct", "Limb % per hit", "%", "median N of those lines", "| perceive lines", why=W_PREP, asked=ASKED_PARRY),
    _m("prep_first_s", "First limb one hit from break", "s", "from his first limb hit to the first time a limb has hits-to-break <= 1 (002's formula: ceil((100 - damage) / last hit); "
       "damage clears on a damaged/mangled/trauma GMCP affliction and 180 s after the last hit on that limb, UNVERIFIED in the game)", "| perceive lines, +aff", why=W_PREP, asked=ASKED_PARRY),
    _m("prep_first_limb", "...which limb", "word", "the limb of prep_first_s", "derived", why=W_PREP, asked=ASKED_PARRY),
    _m("prep_first_swings", "...his aimed swings until then", "count", "his aimed swings (parried ones too) from his first limb hit to prep_first_s", "| his blade lines", why=W_PREP, asked=ASKED_PARRY),
    _m("prep_entries", "Limbs brought to one hit from break", "count", "entries of any limb into hits-to-break <= 1 (002's formula)", "| perceive lines, +aff", why=W_PREP, asked=ASKED_PARRY),
    _m("limb_breaks", "Our limb breaks", "count", "+aff damaged<limb>, mangled<limb>, mildtrauma, serioustrauma rows", "+aff", why=W_PREP, asked=ASKED_PARRY),
    _m("parry_cover", "His aimed blades into our parry", "ratio", "his aimed blades at the limb we parried (GMCP +def parrying) / his aimed blades", "| blade lines, +def", why=W_PARRY, asked=ASKED_PARRY),
    _m("parry_parried", "Blades we parried", "count", f"'{om.PARRIED_LINE}' rows after one of his blades", "| parry line", why=W_PARRY, asked=ASKED_PARRY),
    _m("parry_rate", "Parry success at the parried limb", "ratio", "parried / his aimed blades at the parried limb (bypassed and failed ones count as not parried)", "derived", why=W_PARRY, asked=ASKED_PARRY),
    _m("parry_failed_para", "...landed with paralysis on us", "count", "aimed blades at the parried limb that landed with no bypass line while GMCP had paralysis on us", "| blade lines, +aff", why=W_PARRY, asked=ASKED_PARRY),
    _m("parry_failed_other", "...landed, no paralysis, no bypass line", "count", "the rest of the landed blades at the parried limb", "derived", why=W_PARRY, asked=ASKED_PARRY),
    _m("parry_leg_share", "Time our parry was on a leg", "ratio", "seconds with +def parrying (left/right leg) / seconds with any parry", "+def parrying", why=W_PARRY, asked=ASKED_PARRY),
    _m("bypass_lines", "Bypass lines", "count", "rows of opponent_model.BYPASS_LINES (nausea: 'bats your weak attempt to defend ... aside')", "| bypass lines", why=W_BYPASS, asked=ASKED_PARRY),
    _m("bypass_at_parry", "...before a blade at the parried limb", "count", "bypass lines whose next blade was aimed at the parried limb", "| bypass + blade lines", why=W_BYPASS, asked=ASKED_PARRY),
    _m("bypass_nausea_share", "...with nausea on us", "ratio", "bypass lines with GMCP nausea on us / bypass lines", "+aff nausea", why=W_BYPASS, asked=ASKED_PARRY),
    _m("nausea_uptime", "Our nausea uptime", "ratio", "seconds with GMCP nausea on us / fight seconds", "+aff/-aff nausea", why=W_BYPASS, asked=ASKED_PARRY),
    _m("parry_blocked_share", "His aimed swings with our parry shut", "ratio", "his aimed swings with nausea or paralysis on us / his aimed swings (the parry choice did not matter then)", "+aff, | blade lines", why=W_BYPASS, asked=ASKED_PARRY),
    _m("resp_parried_n", "His swings after a parried swing", "count", "aimed swing pairs <= 10 s apart whose first was parried (opponent_model.limb_response)", "| blade lines", why=W_RESPONSE, asked=ASKED_PARRY),
    _m("resp_parried_same", "...next at the same limb", "ratio", "same / resp_parried_n", "derived", why=W_RESPONSE, asked=ASKED_PARRY),
    _m("resp_parried_mirror", "...next at the mirror limb", "ratio", "mirror (left<->right) / resp_parried_n", "derived", why=W_RESPONSE, asked=ASKED_PARRY),
    _m("resp_parried_other", "...next at another limb", "ratio", "other / resp_parried_n", "derived", why=W_RESPONSE, asked=ASKED_PARRY),
    _m("resp_hit_n", "His swings after a landed swing", "count", "the same pairs whose first landed", "| blade lines", why=W_RESPONSE, asked=ASKED_PARRY),
    _m("resp_hit_same", "...next at the same limb", "ratio", "same / resp_hit_n", "derived", why=W_RESPONSE, asked=ASKED_PARRY),
    _m("resp_hit_mirror", "...next at the mirror limb", "ratio", "mirror / resp_hit_n", "derived", why=W_RESPONSE, asked=ASKED_PARRY),
    _m("resp_hit_other", "...next at another limb", "ratio", "other / resp_hit_n", "derived", why=W_RESPONSE, asked=ASKED_PARRY),
]
MEASURE_KEYS = [m["id"] for m in MEASURES]
_MEASURE = {m["id"]: m for m in MEASURES}

# Measures asked for (or needed by one above) that are not built yet: what each needs.
PROPOSED = [
    {"id": "disfigure_cost_s", "added": "2026-12-16", "asked_by": ASKED,
     "reason": "price DISFIGURE (disloyalty) against its value per second of uptime",
     "needs": "our own 'Equilibrium used' row after a DISFIGURE in a fight log; kb has only BASE 3.00 s of equilibrium (abadmin.json id 140, Necromancy)"},
    {"id": "disloyalty_duration_s", "added": "2026-12-16", "asked_by": ASKED,
     "reason": "the value of disloyalty is rate x uptime, and its uptime is capped by its duration",
     "needs": "a fight or a test where it is not cured: AFFLICTION SHOW disloyalty names no duration (kb/raw/live/affliction_show/disloyalty.txt)"},
    {"id": "server_default_cure_order", "added": "2026-12-16", "asked_by": ASKED,
     "reason": "an opponent who never set priorities cures in the server's own order; our prior is ataxia_defaultCuringPrios instead",
     "needs": "a capture of the untouched server default (CURING PRIORITY LIST on a fresh character); not in kb"},
    {"id": "his_health_row", "added": "2026-12-16", "asked_by": ASKED, "reason": W_DAMAGE,
     "needs": "a row with his health (ASSESS, or a damage line of ours); our logs have none"},
    {"id": "his_mana_row", "added": "2026-12-16", "asked_by": ASKED, "reason": "mana on both sides",
     "needs": "a row with his mana; our logs have none"},
    {"id": "prompt_word_percent", "added": "2026-12-16", "asked_by": ASKED,
     "reason": "the mana counterfactual and the danger line in numbers, not prompt words",
     "needs": "the health and mana percentage behind Full/Healthy/Wounded/... and High/Medium/Low/Very Low (a HELP PROMPT capture)"},
    {"id": "icicle_vial_contents", "added": "2026-12-16", "asked_by": ASKED,
     "reason": "his 'takes a drink from an enchanted icicle vial' (46 in our 2026-12-16 Runewarden log): if it is immunity, the voyria waste changes",
     "needs": "UNVERIFIED: no kb page or trigger names that vial (git grep 'icicle vial' in kb/ and src_new/: only raw logs). PROBE or a sip line after a voyria landing"},
    {"id": "round_value", "added": "2026-12-16", "asked_by": ASKED,
     "reason": "price a round of ours (rebound hold, offense cost of a defence) in the same units as his denied blades",
     "needs": "a value model of our landings (lock progress per round); the scorecard counts rounds only"},
    {"id": "endure_value", "added": "2026-12-16", "asked_by": ASKED,
     "reason": "ENDURE (65 in our 2026-12-16 Runewarden log) is a defensive action against paralysis",
     "needs": "the game's line when endure drives off paralysis; none in our logs, so it is not scored as an event"},
    {"id": "parry_fly_cost_s", "added": "2026-12-16", "asked_by": ASKED,
     "reason": "the offense cost of a parry change and of FLY",
     "needs": "a 'Balance used' or 'Equilibrium used' row after them; none in our logs (they print none)"},
    {"id": "bypass_lines_other", "added": "2026-12-16", "asked_by": ASKED_PARRY, "reason": W_BYPASS,
     "needs": "the game's line for each other parry bypass: Monk HYPERFOCUS and the Gaital form (kb/classes/monk.md:183,189), Priest "
              "UNFLINCHING (priest.md:237), Unnamable TONGUES (unnamable.md:219), Blademaster AIRFIST (blademaster.md:137), Sylvan "
              "VINEWREATHE (sylvan.md:58), enmesh (afflictions database.md:89); none is in a log we hold"},
    {"id": "parry_switch_cost_s", "added": "2026-12-16", "asked_by": ASKED_PARRY, "reason": W_PARRY,
     "needs": "whether PARRY takes or needs balance, and the delay until it holds: the log shows 'parry ... was added to your balance "
              "queue', so it waits for balance; no 'Balance used' row follows it"},
    {"id": "uptime_other_classes", "added": "2026-12-16", "asked_by": ASKED,
     "reason": "offense uptime for Monk, Magi, Runewarden and the rest",
     "needs": "a Delivery with our landing lines in tools/opponent_model.py (only Apostate and Serpent have one)"},
]


# --------------------------------------------------------------------------------------------------
# Small helpers
# --------------------------------------------------------------------------------------------------
class Steps:
    """A value that changes at given times; `init` holds before the first change."""

    def __init__(self, init):
        self.init, self.ts, self.vs = init, [], []

    def set(self, t, v):
        last = self.vs[-1] if self.vs else self.init
        if v == last:
            return
        if self.ts and self.ts[-1] == t:
            self.vs[-1] = v
            return
        self.ts.append(t)
        self.vs.append(v)

    def at(self, t):
        i = bisect.bisect_right(self.ts, t) - 1
        return self.vs[i] if i >= 0 else self.init

    def segments(self, t0, t1):
        if t1 <= t0:
            return
        i = bisect.bisect_right(self.ts, t0) - 1
        v = self.vs[i] if i >= 0 else self.init
        a = t0
        for j in range(i + 1, len(self.ts)):
            if self.ts[j] >= t1:
                break
            yield a, self.ts[j], v
            a, v = self.ts[j], self.vs[j]
        yield a, t1, v

    def time_where(self, t0, t1, pred):
        return sum(b - a for a, b, v in self.segments(t0, t1) if pred(v))

    def mean(self, t0, t1, fn):
        if t1 <= t0:
            return None
        return sum((b - a) * fn(v) for a, b, v in self.segments(t0, t1)) / (t1 - t0)

    def entries(self, pred):
        """Times at which pred(value) becomes true."""
        out, prev = [], pred(self.init)
        for t, v in zip(self.ts, self.vs):
            p = pred(v)
            if p and not prev:
                out.append(t)
            prev = p
        return out


def lock_level(affs):
    lvl = None
    for name, need in om.LOCKS:
        if set(need) <= affs:
            lvl = name
    return lvl


def missing_to_next(affs):
    for name, need in om.LOCKS:
        miss = set(need) - affs
        if miss:
            return name, len(miss)
    return None, 0


def one_from(affs):
    """The lock that is one piece away (None if none): a new critical point starts when this changes."""
    name, n = missing_to_next(affs)
    return name if n == 1 else None


def pieces(affs):
    return len(om.LOCK_AFFS & affs)


def med(xs):
    return round(statistics.median(xs), 3) if xs else None


def mean(xs):
    return round(statistics.mean(xs), 3) if xs else None


def fmt(v, unit=""):
    if v is None:
        return NM
    if isinstance(v, float):
        v = round(v, 2)
    return f"{v}{(' ' + unit) if unit and unit not in ('count', 'word', 'ratio') else ''}"


def aff_name(text):
    return text.strip().split(" ")[0] if text.strip() else ""


# --------------------------------------------------------------------------------------------------
# Reading a log
# --------------------------------------------------------------------------------------------------
def read_log(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        lines = f.readlines()
    meta, rows = om.parse_log(lines)
    meta["path"] = path
    meta["log"] = os.path.basename(path)
    for line in lines:
        if line.startswith("# LEVI fight log"):
            m = re.search(r"\| version (\S+)", line)
            meta["version"] = m.group(1) if m else None
            m = re.search(r"\| started (\S+ \S+)", line)
            meta["started"] = m.group(1) if m else None
        m = STOP_RE.match(line.strip())
        if m:
            meta["stopped"] = m.group(1)
    meta.setdefault("stopped", None)
    meta.setdefault("started", None)
    meta.setdefault("version", None)
    return meta, rows


def outcome_of(meta):
    s = meta.get("stopped")
    if not s:
        return "no result (log has no stop row)"
    if s.startswith("we killed"):
        return "win"
    if s.startswith("we died"):
        return "loss"
    if "arena" in s.lower():
        return "arena: " + s
    return "no result (" + re.sub(r" for \d+ s$", "", s) + ")"


# --------------------------------------------------------------------------------------------------
# Scoring one fight
# --------------------------------------------------------------------------------------------------
def score_fight(meta, rows, layers, clock=None):
    name = meta["opponent"]
    T = re.escape(name)
    cm = layers.cmap
    t0, t1 = rows[0][1], rows[-1][1]
    S = {"meta": meta, "t0": t0, "t1": t1, "v": {}}
    v = S["v"]
    v["outcome"] = outcome_of(meta)
    v["duration_s"] = round(t1 - t0, 1)

    # --- his class, our delivery, his cure rows (as opponent_model.learn_opponent picks them) ---
    cls, how = om.detect_class(meta, rows, layers.class_rows, layers.class_skills)
    S["opp_class"], S["opp_class_how"] = cls, how
    if cls:
        crow = layers.rows_for(cls)
    else:
        pats = [(r, om._compile(r["line"], name)) for r in layers.class_rows if r["line"]]
        seen = {r["name"] for _, _, k, x in rows if k == "|" for r, p in pats if p.match(x)}
        crow = [r for r in layers.class_rows if r["name"] in seen]
    delivery = layers.delivery_for(meta.get("our_class"))
    ex = om.extract_events(meta, rows, cm, crow, cls, delivery)
    casts = sorted(ex["casts"])
    S["casts"] = casts

    # --- the learner, run step by step so his afflictions become a timeline ---
    L = om.Learner(cm, layers.universal, crow)
    belief = Steps(frozenset())
    landings = []
    for e in ex["events"]:
        L._accrue(e["t"])
        L.expire_watches(e["t"])
        if e["type"] == "give":
            aff = e.get("aff") or (om.curse_aff(e["curse"], L.held) if e.get("curse") else None)
            if aff and aff != "curseward":
                h = L.held.get(aff)
                landings.append({"t": e["t"], "row": e["row"], "aff": aff, "on": bool(h and h["status"] == "on")})
            L.give(e)
        else:
            L.cure(e)
        belief.set(e["t"], frozenset(a for a, h in L.held.items() if h["status"] in ("on", "maybe")))
    L.expire_watches(float("inf"))
    S["belief"], S["landings"], S["learner"] = belief, landings, L
    S["give_source"] = ex["give_source"]

    # --- our side from GMCP and prompts; his presence; the tracker ---
    ours, defs, tracker = Steps(frozenset()), Steps(frozenset()), Steps(frozenset())
    eq, bal, mana, health = Steps(True), Steps(True), Steps(None), Steps(None)
    present = Steps(True)
    cur_aff, cur_def, cur_tar = set(), set(), set()
    held_before = {}
    leave_re = re.compile(rf"^(?:[A-Z][\w\-' ]*, )?{T}(?:, [^.]*?,)? leaves (?:to the|into|through)")
    leave_re2 = re.compile(rf"\b{T}\b.*\bleaves to the \w+\.$")
    name_re = re.compile(rf"\b{T}\b")
    last_text = None
    for row, t, kind, text in rows:
        if kind == "+aff":
            cur_aff.add(aff_name(text))
            ours.set(t, frozenset(cur_aff))
        elif kind == "-aff":
            cur_aff.discard(aff_name(text))
            ours.set(t, frozenset(cur_aff))
        elif kind == "+def":
            cur_def.add(text.strip().split(" ")[0])
            defs.set(t, frozenset(cur_def))
        elif kind == "-def":
            cur_def.discard(text.strip().split(" ")[0])
            defs.set(t, frozenset(cur_def))
        elif kind == "+tar":
            # One row can list several afflictions (misc_scripts/026 writes the event's list, space-joined): each counts
            # (third review R3-4; aff_name took only the first).
            seen = set()
            for a in text.split():
                if a not in seen:                  # once per affliction per row (fourth review R4-2)
                    seen.add(a)
                    held_before[a] = a in cur_tar  # what a later !tar row restores (re-review N6)
                cur_tar.add(a)
            tracker.set(t, frozenset(cur_tar))
        elif kind == "-tar":
            cur_tar.discard(aff_name(text))
            tracker.set(t, frozenset(cur_tar))
        elif kind == "!tar":
            # "!tar <kind> <afflictions>": a block line took these gives back (misc_scripts/026, ataxia/017).
            for a in text.split()[1:]:
                a = aff_name(a)
                if not held_before.get(a, False):  # an affliction held before the blocked give stays held
                    cur_tar.discard(a)
            tracker.set(t, frozenset(cur_tar))
        elif kind == "P":
            m = re.search(r"H: ([A-Za-z ]+),", text)
            health.set(t, m.group(1).strip() if m else health.at(t))
            m = re.search(r"M: ([A-Za-z ]+),", text)
            mana.set(t, m.group(1).strip() if m else mana.at(t))
            flags = text.split()[-1] if text.split() else ""
            eq.set(t, "e" in flags)
            bal.set(t, "x" in flags)
        elif kind == "|":
            if text.startswith("(") or text.startswith('"'):
                pass
            elif leave_re.match(text) or leave_re2.search(text):
                present.set(t, False)
            elif TUMBLE_OUT_RE.match(text) or FLY_RE.match(text):
                present.set(t, False)
            elif EXITS_RE.match(text) and last_text is not None:
                present.set(t, bool(name_re.search(last_text)))
            elif name_re.search(text):
                present.set(t, True)
            last_text = text
    S.update(ours=ours, defs=defs, tracker=tracker, eq=eq, bal=bal, mana=mana, health=health, present=present)

    # --- his actions (opponent_model), with the raw lists ---
    cure_res = [om._compile(tpl, name) for _, tpl, _ in om.UNIVERSAL_LINES] + \
               [om._compile(r["line"], name) for r in layers.class_rows if r["line"]]
    if delivery:
        cure_res.append(re.compile(delivery.line_hint(name)))
    detail = {}
    acc = om.account_actions(meta, rows, cm, cure_res, L.intervals, casts, detail=detail)
    S["acc"], S["detail"] = acc, detail
    packets = sorted(detail.get("packets", []))
    S["packets"] = packets
    v["his_attack_gap_s"] = acc["attack_interval"].get("median")

    _score_offense(S, clock)
    _score_locks(S)
    _score_cures(S)
    _score_windows(S, layers)
    _score_defences(S, rows, layers)
    _score_rebounding(S, rows)
    _score_damage(S, rows)
    _score_mana(S, rows)
    _score_parry(S, rows)
    if not acc.get("opponent_rows"):
        # No row names him: nothing of his was parsed, so his side is not measured (never 0).
        for k in NEEDS_HIS_ROWS:
            v[k] = None
        S["falcon"] = {k: None for k in S["falcon"]}
    return S


# The measures that need at least one row naming him (opponent_model account_actions "opponent_rows").
NEEDS_HIS_ROWS = ("dmg_his", "dmg_falcon", "dmg_other_creature", "dmg_bleed", "dmg_unattributed", "reb_self_drops",
                  "reb_lost_s", "reb_razes", "reb_rebounds", "falcon_dmg_per_min", "falcon_lines_per_min",
                  "def_denied_blades", "def_denied_lock", "def_denied_limb_pct", "his_attack_gap_s", "hold_net_blades")


def _score_offense(S, clock):
    v, casts = S["v"], S["casts"]
    t0, t1 = S["t0"], S["t1"]
    gaps = [b - a for a, b in zip(casts, casts[1:]) if b - a <= 4.0]
    c = clock or (med(gaps) if len(gaps) >= 3 else None)
    S["clock"] = c
    v["rounds_sent"] = len(casts) if S["meta"].get("our_class") and casts is not None and (casts or S["give_source"] == "lines") else None
    v["round_clock_s"] = c
    keys = ("gap_no_target_s", "gap_prone_s", "gap_paralysis_s", "gap_other_aff_s", "gap_defence_s", "gap_baleq_s", "gap_free_s")
    if not casts or not c:
        for k in ("rounds_possible", "offense_uptime") + keys:
            v[k] = None
        if not casts:
            v["rounds_sent"] = None
        return
    here = S["present"].time_where(t0, t1, bool)
    v["rounds_possible"] = round(here / c, 1)
    v["offense_uptime"] = round(len(casts) / (here / c), 3) if here > 0 else None
    S["gap_windows"] = []
    edges = [t0 - c] + casts + [t1]
    for a, b in zip(edges, edges[1:]):
        if b - a > c:
            S["gap_windows"].append((a + c, b))
    v.update({k: 0.0 for k in keys})
    S["_gap_keys"] = keys


def classify_gap_slices(S, def_windows):
    """Give each GAP_STEP slice of the offense gaps one cause, in a fixed order."""
    v = S["v"]
    if "_gap_keys" not in S:
        return
    ours, present, eq, bal = S["ours"], S["present"], S["eq"], S["bal"]
    def_windows = sorted(def_windows)
    for a, b in S["gap_windows"]:
        t = a
        while t < b:
            dt = min(GAP_STEP, b - t)
            mid = t + dt / 2
            on = ours.at(mid)
            if not present.at(mid):
                k = "gap_no_target_s"
            elif "prone" in on:
                k = "gap_prone_s"
            elif "paralysis" in on:
                k = "gap_paralysis_s"
            elif any(x in on for x in OUR_STOPPERS_OTHER):
                k = "gap_other_aff_s"
            elif any(x <= mid < y for x, y in def_windows):
                k = "gap_defence_s"
            elif not eq.at(mid) or not bal.at(mid):
                k = "gap_baleq_s"
            else:
                k = "gap_free_s"
            v[k] += dt
            t += dt
    for k in S["_gap_keys"]:
        v[k] = round(v[k], 1)


def _score_locks(S):
    v, t0, t1 = S["v"], S["t0"], S["t1"]
    B, O, TR = S["belief"], S["ours"], S["tracker"]
    lv = lambda need: (lambda s: set(need) <= s)
    soft, hard, true = (x[1] for x in om.LOCKS)
    if S["landings"] or S["give_source"] != "none":
        v["his_pieces_mean"] = round(B.mean(t0, t1, pieces), 2)
        v["his_softlock_s"] = round(B.time_where(t0, t1, lv(soft)), 1)
        v["his_hardlock_s"] = round(B.time_where(t0, t1, lv(hard)), 1)
        v["his_truelock_s"] = round(B.time_where(t0, t1, lv(true)), 1)
        v["crit_his"], v["crit_his_done"] = _crit(B)
    else:
        for k in ("his_pieces_mean", "his_softlock_s", "his_hardlock_s", "his_truelock_s", "crit_his", "crit_his_done"):
            v[k] = None
    v["his_softlock_s_tracker"] = round(TR.time_where(t0, t1, lv(soft)), 1) if TR.ts else None
    v["our_pieces_mean"] = round(O.mean(t0, t1, pieces), 2) if O.ts else None
    v["our_softlock_s"] = round(O.time_where(t0, t1, lv(soft)), 1) if O.ts else None
    v["our_hardlock_s"] = round(O.time_where(t0, t1, lv(hard)), 1) if O.ts else None
    v["our_truelock_s"] = round(O.time_where(t0, t1, lv(true)), 1) if O.ts else None
    v["crit_ours"], v["crit_ours_done"] = _crit(O) if O.ts else (None, None)
    S["crit_his_steps"] = Steps(None)
    S["crit_ours_steps"] = Steps(None)
    for st, src in ((S["crit_his_steps"], B), (S["crit_ours_steps"], O)):
        for t, val in zip(src.ts, src.vs):
            st.set(t, one_from(val))


def _crit(steps):
    entries, prev = [], one_from(steps.init)
    for t, val in zip(steps.ts, steps.vs):
        cur = one_from(val)
        if cur and cur != prev:
            entries.append((t, cur))
        prev = cur
    done = 0
    for t, name in entries:
        need = dict(om.LOCKS)[name]
        if any(set(need) <= val for a, b, val in steps.segments(t, t + CRIT_FOLLOW)):
            done += 1
    return len(entries), done


# --------------------------------------------------------------------------------------------------
# Limb prep, parry, bypass and his response (the maintainer, 2026-12-16)
# --------------------------------------------------------------------------------------------------
BREAK_AFFS = {"damagedhead": "head", "mangledhead": "head", "mildtrauma": "torso", "serioustrauma": "torso",
              "damagedleftarm": "left arm", "mangledleftarm": "left arm", "damagedrightarm": "right arm",
              "mangledrightarm": "right arm", "damagedleftleg": "left leg", "mangledleftleg": "left leg",
              "damagedrightleg": "right leg", "mangledrightleg": "right leg"}
LIMB_RESET_S = 180.0      # 002_Track_The_Damage.lua: tempTimer(180, ataxia_resetLimbDamage); UNVERIFIED in the game
DEFAULT_LAST_HIT = 12.5   # 002: ataxia_selfHitsToBreak uses 12.5 when a limb has no last hit


class LimbState:
    """Our limb damage as self_limb_tracking/002 keeps it (ataxia_raiseLimbDamage, ataxia_selfHitsToBreak,
    ataxia_brokenLimbFound), so the scorecard and tools/parry_sim.py read the same numbers as the Lua."""

    def __init__(self):
        self.dmg = {l: 0.0 for l in om.LIMBS}
        self.last = {l: 0.0 for l in om.LIMBS}
        self.at = {l: None for l in om.LIMBS}

    def tick(self, t):
        for l in om.LIMBS:
            if self.at[l] is not None and t - self.at[l] >= LIMB_RESET_S:
                self.clear(l)

    def hit(self, limb, pct, t=None):
        old = self.dmg[limb]
        new = old + pct
        if old < 100 and new > 100:      # 002: one hit cannot push a limb past 100%
            new = 100.0
        self.dmg[limb] = min(new, 200.0)
        self.last[limb] = pct
        self.at[limb] = t

    def clear(self, limb):
        self.dmg[limb], self.last[limb], self.at[limb] = 0.0, 0.0, None

    def hits_to_break(self, limb):
        rem = 100 - self.dmg[limb]
        if rem <= 0:
            return 0
        last = self.last[limb] or DEFAULT_LAST_HIT
        return int(-(-round(rem, 6) // last))

    def snapshot(self):
        return {l: self.hits_to_break(l) for l in om.LIMBS}


def _score_parry(S, rows):
    v, meta = S["v"], S["meta"]
    T = re.escape(meta["opponent"])
    perceive_re = re.compile(rf"^As {T} \w+ into you, you perceive that \w+ has dealt ([\d.]+)% damage to your ({'|'.join(om.LIMBS)})\.$")
    swings = om.limb_swings(meta, rows)
    S["swings"] = swings
    aimed = [s for s in swings if s["limb"]]
    blades = [b for s in swings for b in s["blades"] if b["limb"]]
    # --- prep timeline (002's numbers) ---
    st, prep, first_hit, breaks, hit_pcts = LimbState(), [], None, 0, []
    prepped = set()
    for row, t, kind, text in rows:
        st.tick(t)
        if kind == "+aff" and text.split(" ")[0] in BREAK_AFFS:
            breaks += 1
            st.clear(BREAK_AFFS[text.split(" ")[0]])
            prepped.discard(BREAK_AFFS[text.split(" ")[0]])
            continue
        if kind != "|":
            continue
        m = perceive_re.match(text)
        if not m:
            continue
        pct_, limb = float(m.group(1)), m.group(2)
        hit_pcts.append(pct_)
        first_hit = t if first_hit is None else first_hit
        st.hit(limb, pct_, t)
        snap = st.snapshot()
        prep.append({"t": t, "limb": limb, "pct": pct_, "dmg": round(st.dmg[limb], 1), "hits": snap, "dmgs": dict(st.dmg)})
        for l, h in snap.items():
            if h <= 1 and l not in prepped:
                prepped.add(l)
                prep[-1].setdefault("entered", []).append(l)
        for l in list(prepped):
            if snap[l] > 1:
                prepped.discard(l)
    S["prep"] = prep
    v["limb_hits"] = len(hit_pcts) if blades or hit_pcts else None
    v["limb_hit_pct"] = round(med(hit_pcts), 2) if hit_pcts else None
    entries = [(p["t"], l) for p in prep for l in p.get("entered", [])]
    v["prep_entries"] = len(entries) if hit_pcts else None
    v["limb_breaks"] = breaks if (hit_pcts or blades) else None
    if entries:
        t_first, l_first = entries[0]
        v["prep_first_s"] = round(t_first - first_hit, 1)
        v["prep_first_limb"] = l_first
        v["prep_first_swings"] = sum(1 for s in aimed if first_hit <= s["t"] <= t_first)
    else:
        v["prep_first_s"] = v["prep_first_limb"] = v["prep_first_swings"] = None
    # --- the parry ---
    at_parry = [b for b in blades if b["parry"] and b["limb"] == b["parry"]]
    parried = [b for b in at_parry if b["outcome"] == "parried"]
    landed = [b for b in at_parry if b["outcome"] == "hit"]
    v["parry_cover"] = round(len(at_parry) / len(blades), 3) if blades else None
    v["parry_parried"] = sum(1 for b in blades if b["outcome"] == "parried") if blades else None
    v["parry_rate"] = round(len(parried) / len(at_parry), 3) if at_parry else None
    v["parry_failed_para"] = sum(1 for b in landed if "paralysis" in b["affs"]) if at_parry else None
    v["parry_failed_other"] = sum(1 for b in landed if "paralysis" not in b["affs"]) if at_parry else None
    par = Steps(None)
    for row, t, kind, text in rows:
        if kind == "+def" and text.startswith("parrying"):
            m = re.search(r"\((.+)\)", text)
            par.set(t, m.group(1) if m else None)
        elif kind == "-def" and text.startswith("parrying"):
            par.set(t, None)
    t0, t1 = S["t0"], S["t1"]
    any_s = par.time_where(t0, t1, lambda x: x is not None)
    S["parry_time"] = {l: round(par.time_where(t0, t1, lambda x, l=l: x == l), 1) for l in om.LIMBS}
    v["parry_leg_share"] = round(par.time_where(t0, t1, lambda x: bool(x) and "leg" in x) / any_s, 3) if any_s else None
    # --- bypass ---
    all_bl = [b for s in swings for b in s["blades"]]
    byp = [b for b in all_bl if b["bypass"]]
    nlines = sum(1 for _, _, k, x in rows if k == "|" and any(om._compile(tpl, meta["opponent"]).match(x) for tpl, _, _ in om.BYPASS_LINES))
    v["bypass_lines"] = nlines if (blades or nlines) else None
    v["bypass_at_parry"] = sum(1 for b in byp if b["limb"] and b["limb"] == b["parry"]) if (blades or nlines) else None
    v["bypass_nausea_share"] = round(sum(1 for b in byp if "nausea" in b["affs"]) / len(byp), 3) if byp else None
    dur = t1 - t0
    v["nausea_uptime"] = round(S["ours"].time_where(t0, t1, lambda a: "nausea" in a) / dur, 3) if dur > 0 else None
    S["para_share"] = round(sum(1 for s in aimed if "paralysis" in s["blades"][0]["affs"]) / len(aimed), 3) if aimed else None
    v["parry_blocked_share"] = round(sum(1 for s in aimed if {"nausea", "paralysis"} & s["blades"][0]["affs"]) / len(aimed), 3) if aimed else None
    # --- his response ---
    r = om.limb_response(swings)
    S["response"] = r
    for k in ("parried", "hit"):
        d = r["after"][k]
        v[f"resp_{k}_n"] = d["n"] if aimed else None
        for rel in ("same", "mirror", "other"):
            v[f"resp_{k}_{rel}"] = d[rel + "_p"]


def _score_cures(S):
    v, L = S["v"], S["learner"]
    uses = {ch: sorted(ts) for ch, ts in L.uses.items() if ch != "eat-other"}
    S["uses"] = uses
    v["his_cures"] = sum(len(x) for x in uses.values()) if uses else None
    eat = uses.get("eat", [])
    busy = [x for x in L.busy_gaps.get("eat", []) if x <= 10.0]
    allg = [b - a for a, b in zip(eat, eat[1:]) if b - a <= 60.0]
    v["his_eat_clock_s"] = med(busy) if len(busy) >= 5 else med(allg)
    S["his_clocks"] = {}
    for ch, ts in sorted(uses.items()):
        g = [round(b - a, 3) for a, b in zip(ts, ts[1:]) if b - a <= 60.0]
        S["his_clocks"][ch] = {"uses": len(ts), "median_gap": med(g), "min_gap": round(min(g), 3) if g else None,
                               "busy_median": med([x for x in L.busy_gaps[ch] if x <= 10.0]) if ch in L.busy_gaps else None}


def channel_clock(S, layers, ch):
    """(seconds, source) of his channel: OURS this fight when it has 5 gaps, else the kb prior."""
    c = S["his_clocks"].get(ch) or {}
    if c.get("busy_median") and c["uses"] >= 6:
        return c["busy_median"], "OURS busy median"
    if ch in layers.universal:
        return layers.universal[ch]["clock"]
    if ch.startswith("class:"):
        row = next((r for r in layers.class_rows if r["name"] == ch[6:]), None)
        if row and row.get("cooldown"):
            return row["cooldown"]
        if row and row.get("balance"):
            return row["balance"]
        if c.get("min_gap"):
            return c["min_gap"], "OURS smallest gap (a lower bound)"
    return None, "unknown"


def cures_for(cm, layers, ch, aff):
    if ch == "eat":
        return aff in cm.eat_all
    if ch == "smoke":
        return aff in cm.smoke
    if ch == "apply":
        return any(aff in s for s in cm.apply.values())
    if ch == "focus":
        return aff in cm.focus
    if ch == "tree":
        return aff in cm.random_pool
    if ch == "sip":
        return any(aff in s for s in cm.sip.values())
    if ch.startswith("class:"):
        r = next((r for r in layers.class_rows if r["name"] == ch[6:]), None)
        if not r:
            return False
        if r["all"]:
            return True
        if r["specific"] or r["first"]:
            return aff in r["specific"] or aff in r["first"] or (r["random"] and aff in (r.get("pool") or cm.random_pool))
        return aff in (r.get("pool") or cm.random_pool)
    return False


def _score_windows(S, layers):
    """The seconds after he spends a channel: a piece given then cannot be cured by that channel."""
    v, cm = S["v"], layers.cmap
    uses = S["uses"]
    clocks = {ch: channel_clock(S, layers, ch) for ch in set(uses) | {"eat", "smoke", "apply", "focus", "tree"}}
    S["channel_clocks"] = clocks
    if not S["landings"]:
        for k in ("landings", "wasted_on", "wasted_fast", "in_window", "in_full_window", "out_window",
                  "wasted_ready", "wasted_ready_cost_s"):
            v[k] = None
        return

    def spent(ch, t):
        ts = uses.get(ch, [])
        sec = clocks.get(ch, (None,))[0]
        if not ts or not sec:
            return False
        i = bisect.bisect_right(ts, t) - 1
        return i >= 0 and t - ts[i] < sec

    inside = full = 0
    for ld in S["landings"]:
        a, t = ld["aff"], ld["t"]
        main = next((ch for ch in ("eat", "smoke", "apply", "focus") if cures_for(cm, layers, ch, a)), None)
        his = [ch for ch in uses if cures_for(cm, layers, ch, a)]
        ld["main"] = main
        ld["in"] = bool(main and spent(main, t))
        ld["full"] = bool(his) and all(spent(ch, t) for ch in his)
        ld["spent"] = [ch for ch in his if spent(ch, t)]
        inside += ld["in"]
        full += ld["full"]
    # Sent into a ready cure: a channel that cures it was ready (last use + his smallest gap, else the kb clock)
    # and its blocker was not on him just before the landing. Tree is random and always a threat: left out.
    def ready_gap(ch):
        c = S["his_clocks"].get(ch) or {}
        if c.get("min_gap"):
            return c["min_gap"]
        return clocks.get(ch, (None,))[0] or channel_clock(S, layers, ch)[0]

    def blockers(ch):
        if ch in layers.universal:
            b = layers.universal[ch].get("blocker")
            return [b] if b else []
        if ch.startswith("class:"):
            r = next((r for r in layers.class_rows if r["name"] == ch[6:]), None)
            return list(r["blockers"]) if r and r["block_mode"] == "any" else []
        return []

    cands = [ch for ch in sorted(set(uses) | {"eat", "smoke", "apply", "focus"}) if ch not in ("tree", "eat-other")]
    gaps = {ch: ready_gap(ch) for ch in cands}
    for ld in S["landings"]:
        a, t = ld["aff"], ld["t"]
        held = S["belief"].at(t - 1e-6)
        ready = []
        for ch in cands:
            if not cures_for(cm, layers, ch, a) or not gaps.get(ch):
                continue
            if ch.startswith("class:") or ch == "sip":
                if ch not in uses:
                    continue                    # a class cure or an elixir he never showed: not assumed
            ts = uses.get(ch, [])
            i = bisect.bisect_right(ts, t) - 1
            if i >= 0 and t - ts[i] < gaps[ch]:
                continue
            if any(b in held for b in blockers(ch)):
                continue
            ready.append(ch)
        ld["ready"] = ready
    per_round = getattr(layers.delivery_for(S["meta"].get("our_class")), "per_action", 1) or 1
    lives = S["learner"].lives
    v["wasted_ready"] = sum(1 for x in S["landings"] if x["ready"])
    v["wasted_ready_cost_s"] = round(v["wasted_ready"] * S["clock"] / per_round, 1) if S.get("clock") else None
    S["ready_note"] = ("sip: the cure behind 'takes a drink from an enchanted icicle vial' is UNVERIFIED (PROPOSED "
                       "icicle_vial_contents); a landing counted ready only through sip is shown apart")
    v["landings"] = len(S["landings"])
    v["wasted_on"] = sum(1 for x in S["landings"] if x["on"])
    v["wasted_fast"] = sum(1 for x in lives if x["life"] <= FAST_CURE)
    v["in_window"], v["in_full_window"] = inside, full
    v["out_window"] = len(S["landings"]) - inside


def _attack_shift(packets, gap, t):
    """His next attack after t, against his rhythm: next - max(t, last + median gap)."""
    if not packets or not gap:
        return None
    i = bisect.bisect_right(packets, t)
    if i >= len(packets) or i == 0:
        return None
    return round(packets[i] - max(t, packets[i - 1] + gap), 3)


def _score_defences(S, rows, layers):
    v, name = S["v"], S["meta"]["opponent"]
    T = re.escape(name)
    acc, detail = S["acc"], S["detail"]
    blades = detail.get("blades", [])
    events = []
    # Costs: the 'used' line within 20 ms after the action's own line.
    def used_after(i, t):
        for j in range(i + 1, min(i + 12, len(rows))):
            _, tj, kj, xj = rows[j]
            if tj - t > 0.02:
                break
            if kj == "|":
                m = EQ_USED_RE.match(xj) or BAL_USED_RE.match(xj)
                if m:
                    return float(m.group(1)), ("eq" if xj.startswith("Equilibrium") else "bal")
        return None, None

    last_parry, tumble_cost, last_room_leave = None, None, None
    for i, (row, t, kind, text) in enumerate(rows):
        if kind != "|":
            continue
        if SHIELD_UP_RE.match(text):
            c, res = used_after(i, t)
            events.append({"kind": "shield", "t": t, "row": row, "cost": c, "res": res})
        elif PARRY_RE.match(text):
            events.append({"kind": "parry", "t": t, "row": row, "cost": None, "res": None, "limb": PARRY_RE.match(text).group(1)})
        elif TUMBLE_BEGIN_RE.match(text):
            tumble_cost = used_after(i, t)
        elif TUMBLE_OUT_RE.match(text) or FLY_RE.match(text):
            c, res = tumble_cost if (TUMBLE_OUT_RE.match(text) and tumble_cost) else used_after(i, t)
            events.append({"kind": "move", "t": t, "row": row, "cost": c, "res": res,
                           "how": "tumble" if TUMBLE_OUT_RE.match(text) else "fly"})
            tumble_cost, last_room_leave = None, t
    # A walk out: he was here, an exits row shows a room without him, and no tumble/fly in the second before.
    P = S["present"]
    for t, val in zip(P.ts, P.vs):
        if not val and not any(abs(e["t"] - t) <= 1.0 for e in events if e["kind"] == "move"):
            row = next((r for r, tt, k, x in rows if tt >= t and k == "|"), None)
            txt = next((x for r, tt, k, x in rows if tt >= t and k == "|"), "")
            if EXITS_RE.match(txt):
                events.append({"kind": "move", "t": t, "row": row, "cost": None, "res": None, "how": "walk"})
    # Rebounding: the aura coming up (GMCP), costed by the smoke that raised it.
    reb_up = [t for t, kind in _def_changes(rows, "rebounding") if kind]
    for t in reb_up:
        events.append({"kind": "rebounding", "t": t, "row": None, "cost": None, "res": "smoke"})
    events.sort(key=lambda e: e["t"])

    # Each event's life: until the next event of the same kind, its -def, or 30 s.
    def_end = {"shield": [t for t, up in _def_changes(rows, "shield") if not up],
               "rebounding": [t for t, up in _def_changes(rows, "rebounding") if not up]}
    by_kind = {}
    for e in events:
        by_kind.setdefault(e["kind"], []).append(e)
    for k, es in by_kind.items():
        for a, b in zip(es, es[1:] + [None]):
            end = b["t"] if b else S["t1"]
            if k in def_end:
                nxt = [x for x in def_end[k] if x > a["t"]]
                if nxt:
                    end = min(end, nxt[0])
            if k == "move":
                end = min(end, a["t"] + 30.0)
            a["end"] = end

    pb = acc["per_blade"]
    lock_per_blade = None
    if acc["landed"]:
        lock_per_blade = sum(n for aff, n in (pb.get("affs") or {}).items() if aff in om.LOCK_AFFS) / acc["landed"]
    S["lock_per_blade"] = lock_per_blade
    gap = acc["attack_interval"].get("median")
    eat_ts = S["uses"].get("eat", [])
    eat_clock = S["v"].get("his_eat_clock_s")
    def_windows = []
    for e in events:
        a, b = e["t"], e["end"]
        e["here"] = P.at(a - 0.001) if e["kind"] == "move" else P.at(a + 0.001)
        dk = {"shield": ("shield",), "rebounding": ("rebounding",), "parry": ("parry",), "move": ()}[e["kind"]]
        den = [bl for bl in blades if bl["denied"] in dk and a <= bl["t"] <= b + 0.01]
        e["denied"] = len(den)
        e["denied_lock"] = round(len(den) * lock_per_blade, 2) if lock_per_blade is not None else None
        e["denied_limb"] = round(len(den) * (pb.get("limb_mean_pct") or 0), 1) if acc["landed"] else None
        e["denied_health"] = round(len(den) * acc["per_reached_blade_health"]) if acc["reached"] else None
        e["attack_shift"] = _attack_shift(S["packets"], gap, a)
        e["eat_shift"] = _attack_shift(eat_ts, eat_clock, a) if eat_ts and eat_clock else None
        after = [p for p in S["packets"] if a < p <= a + WINDOW_AFTER]
        e["attacks_after"] = len(after)
        e["crit_ours"] = S["crit_ours_steps"].at(a)
        e["crit_his"] = S["crit_his_steps"].at(a)
        if e["cost"]:
            other = S["bal"] if e["res"] == "eq" else S["eq"]
            e["offense_cost"] = round(other.time_where(a, a + e["cost"], bool), 2)
            def_windows.append((a, a + e["cost"]))
        else:
            e["offense_cost"] = None
        e["no_help"] = not e["here"] and not e["denied"]
        if e["kind"] == "shield" and not e["no_help"]:
            took = [c for c in S["casts"] if a < c <= b + 0.05 and abs(c - b) <= 0.05]
            his = [bl for bl in blades if a <= bl["t"] <= b]
            if took and not his:
                e["no_help"] = True
                e["why_no_help"] = "our own round took it before he struck"
        if not e["here"] and not e["denied"]:
            e["why_no_help"] = "he was not in the room, and it took no blade"
    S["def_events"] = events
    classify_gap_slices(S, def_windows)

    # Refusals: the command they answer.
    ref_def, ref_other = [], []
    for i, (row, t, kind, text) in enumerate(rows):
        if kind != "|" or not any(p.match(text) for p in REFUSAL_RE):
            continue
        cmd = _answered_command(rows, i)
        rec = {"row": row, "t": t, "line": text, "cmd": cmd}
        (ref_def if cmd and DEFENCE_CMD_RE.match(cmd) else ref_other).append(rec)
    S["refused_def"], S["refused_other"] = ref_def, ref_other

    ctl = [_attack_shift(S["packets"], gap, c) for c in S["casts"]]
    ctl = [x for x in ctl if x is not None]
    sh = [e["attack_shift"] for e in events if e["attack_shift"] is not None and e["here"]]
    v["def_events"] = len(events)
    costs = [e["offense_cost"] for e in events if e["offense_cost"] is not None]
    v["def_offense_cost_s"] = round(sum(costs), 1) if costs else None
    v["def_attack_shift_s"] = med(sh)
    v["ctl_attack_shift_s"] = med(ctl)
    v["shield_attack_shift_s"] = med([e["attack_shift"] for e in events if e["kind"] == "shield" and e["attack_shift"] is not None and e["here"]])
    v["def_eat_shift_s"] = med([e["eat_shift"] for e in events if e["eat_shift"] is not None and e["here"]])
    v["def_denied_blades"] = sum(e["denied"] for e in events) if blades else None
    v["def_denied_lock"] = round(sum(e["denied_lock"] or 0 for e in events), 2) if lock_per_blade is not None else None
    v["def_denied_limb_pct"] = round(sum(e["denied_limb"] or 0 for e in events), 1) if acc["landed"] else None
    v["def_refused"] = len(ref_def)
    v["def_no_help"] = sum(1 for e in events if e["no_help"])
    v["refused_other"] = len(ref_other)


def _answered_command(rows, i):
    """The command a refusal answers: the queued run just before it, or the one send since the
    previous answer. None when the log cannot tell (a burst of sends, another answer between)."""
    t = rows[i][1]
    sends = []
    for j in range(i - 1, max(-1, i - 60), -1):
        _, tj, kj, xj = rows[j]
        if t - tj > 0.6:
            break
        if kj == "|":
            m = RUNNING_RE.match(xj)
            if m:
                return m.group(1).strip().lower()
            if sends:
                break
            return None
        if kj == ">":
            if xj.strip():
                sends.append((tj, xj.strip()))
    if not sends:
        return None
    first_t = sends[0][0]
    same = [s for tj, s in sends if abs(tj - first_t) < 0.002]
    return same[0].lower() if len(same) == 1 else None


def _def_changes(rows, name):
    return [(t, kind == "+def") for _, t, kind, text in rows if kind in ("+def", "-def") and text.strip().split(" ")[0] == name]


def _score_rebounding(S, rows):
    v, detail, casts = S["v"], S["detail"], S["casts"]
    t1 = S["t1"]
    ch = _def_changes(rows, "rebounding")
    ups = [t for t, up in ch if up]
    drops = sorted(detail.get("selfdrops", []))
    v["reb_self_drops"] = len(drops)
    lost = []
    for d in drops:
        nxt = [u for u in ups if u > d]
        lost.append((nxt[0] if nxt else t1) - d)
    v["reb_lost_s"] = round(sum(lost), 1) if drops else 0.0
    blades = detail.get("blades", [])
    reb = [b for b in blades if b["denied"] == "rebounding"]
    raze_line = re.compile(r"razes your aura of rebounding")
    v["reb_razes"] = sum(1 for b in reb if raze_line.search(b["line"]))
    v["reb_rebounds"] = len(reb) - v["reb_razes"]
    smokes = [t for _, t, k, x in rows if k == "|" and REB_SMOKE_RE.match(x)]
    lungs = [t for _, t, k, x in rows if k == "|" and LUNGS_RE.match(x)]
    smoke_s, blocked = [], 0.0
    cm_smoke = None
    try:
        cm_smoke = om.CureMap().smoke if not hasattr(_score_rebounding, "_smoke") else _score_rebounding._smoke
        _score_rebounding._smoke = cm_smoke
    except Exception:
        cm_smoke = set()
    for s in smokes:
        nxt = [x for x in lungs if x > s]
        if not nxt or nxt[0] - s > 10.0:
            continue
        smoke_s.append(nxt[0] - s)
        blocked += sum((b - a) * len(set(val) & cm_smoke) for a, b, val in S["ours"].segments(s, nxt[0]))
    v["reb_smoke_s"] = round(sum(smoke_s), 1) if smokes else None
    v["reb_smoke_blocked_s"] = round(blocked, 1) if smoke_s else None
    S["reb_smokes"] = smokes
    S["rebound_hold"] = rebound_hold_model(S, rows, ups, drops)
    v["hold_net_blades"] = S["rebound_hold"]["B"]["blades_per_round"]


def rebound_hold_model(S, rows, ups, drops):
    """Two counterfactuals for each aura that our own round took (MODEL, not a measurement).

    A, rbhold as coded (006_Rebound_Hold.lua: hold up to HOLD_WINDOW when the aura returns within it;
      enabled = false at :42): we would wait for the aura and then fire. Our round ends the aura in its own
      packet (kb/CONFLICTS.md #102), so the aura meets only his blades that land between its return and our
      held round. A blade counts when it lands within 0.05 s after the return.
    B, hold while the aura is up until he strikes: each aura our round took would instead meet his next
      packet's first blade (a raze or a rebound: one whole blade); our round waits until that packet.
    """
    hold_window = 1.0
    m = None
    if os.path.exists(P_REBOUND_HOLD):
        with open(P_REBOUND_HOLD, encoding="utf-8") as f:
            m = re.search(r"HOLD_WINDOW\s+or\s+([\d.]+)", f.read())
    if m:
        hold_window = float(m.group(1))
    casts, packets = S["casts"], S["packets"]
    clock = S.get("clock")
    a_ops, a_delay, a_blades = 0, 0.0, 0
    for u in ups:
        before = [c for c in casts if u - hold_window <= c < u]
        if before:
            a_ops += 1
            a_delay += u - before[-1]
            a_blades += sum(1 for p in packets if u <= p <= u + 0.05)
    b_ops, b_delay, b_blades = 0, 0.0, 0
    for d in drops:
        nxt = [p for p in packets if p > d]
        if not nxt or nxt[0] - d > 6.0:
            continue
        b_ops += 1
        b_delay += nxt[0] - d
        b_blades += 1
    rounds_lost = (b_delay / clock) if clock else None
    acc = S["acc"]
    pb = acc["per_blade"]
    return {
        "hold_window": hold_window,
        "A": {"holds": a_ops, "delay_s": round(a_delay, 1), "blades": a_blades,
              "rounds_lost": round(a_delay / clock, 1) if clock else None},
        "B": {"holds": b_ops, "delay_s": round(b_delay, 1), "blades": b_blades,
              "rounds_lost": round(rounds_lost, 1) if rounds_lost is not None else None,
              "blades_per_round": round(b_blades / rounds_lost, 2) if rounds_lost else None,
              "limb_pct": round(b_blades * (pb.get("limb_mean_pct") or 0), 1) if acc["landed"] else None,
              "lock_pieces": round(b_blades * S["lock_per_blade"], 2) if S.get("lock_per_blade") is not None else None,
              "health": round(b_blades * acc["per_reached_blade_health"]) if acc["reached"] else None},
        "assumptions": [
            "His packet times are fixed: holding changes nothing he does (no adaptation).",
            "A: our round ends the aura in its own packet (CONFLICTS #102), so only blades within 0.05 s of the return meet it.",
            "B: the first blade of his next packet (within 6 s) meets the aura: one whole blade razes or rebounds; his second blade lands.",
            "A round lost = the delay / our round clock; what a round of ours is worth is not priced (no damage row).",
        ],
    }


def _score_damage(S, rows):
    v, detail = S["v"], S["detail"]
    total = sum(int(m.group(1)) for _, _, k, x in rows if k == "|" for m in [HEALTH_LOST_RE.match(x)] if m)
    bleed = sum(int(m.group(1)) for _, _, k, x in rows if k == "|" for m in [BLEED_RE.match(x)] if m)
    blades = detail.get("blades", [])
    others = detail.get("others", [])
    his = sum(b["health"] for b in blades)
    falcon = sum(b["health"] for b in others if "falcon" in b["line"].lower())
    other = sum(b["health"] for b in others if "falcon" not in b["line"].lower())
    v["dmg_his"], v["dmg_falcon"], v["dmg_other_creature"], v["dmg_bleed"] = his, falcon, other, bleed
    v["dmg_unattributed"] = total - his - falcon - other - bleed
    v["dmg_dealt"] = None
    v["his_mana"] = None
    mins = max((S["t1"] - S["t0"]) / 60.0, 1e-9)
    fl = [b for b in others if "falcon" in b["line"].lower()]
    v["falcon_dmg_per_min"] = round(falcon / mins, 1) if fl else None
    v["falcon_lines_per_min"] = round(len(fl) / mins, 2) if fl else None
    last = [b for b in fl if b["t"] >= S["t1"] - 30.0]
    S["falcon"] = {"lines": len(fl), "health": falcon,
                   "last30_lines_per_min": round(len(last) * 2.0, 2) if fl else None,
                   "last30_dmg_per_min": round(sum(b["health"] for b in last) * 2.0, 1) if fl else None,
                   "per_second": round(falcon / (S["t1"] - S["t0"]), 2) if fl and S["t1"] > S["t0"] else None}


def _score_mana(S, rows):
    v = S["v"]
    M, H = S["mana"], S["health"]
    t0, t1 = S["t0"], S["t1"]
    lvl = lambda w: MANA_LEVELS.index(w) if w in MANA_LEVELS else None
    if not M.ts:
        for k in ("mana_low_s", "mana_low_s_cf", "kena_fires", "kena_avoided_cf"):
            v[k] = None
        S["mana_cf"] = None
        return
    v["mana_low_s"] = round(M.time_where(t0, t1, lambda w: w in ("Low", "Very Low")), 1)
    name = re.escape(S["meta"]["opponent"])
    rune_re = re.compile(rf"^The (\w+) rune flashes bright upon .* (?:in the hand|in the grasp) of {name}\.$")
    runes = [(t, m.group(1)) for _, t, k, x in rows if k == "|" for m in [rune_re.match(x)] if m]
    kena = [t for t, r in runes if r == "kena"]
    mannaz = [t for t, r in runes if r == "mannaz"]
    focus = [t for _, t, k, x in rows if k == "|" and FOCUS_RE.match(x)]
    sips = [(t, m.group(1)) for _, t, k, x in rows if k == "|" for m in [SIP_RE.match(x)] if m]
    # The measured effect of one mana sip, in prompt levels: the level 1 s after against just before.
    eff = []
    for t, what in sips:
        if what != "MANA":
            continue
        a, b = lvl(M.at(t - 0.001)), lvl(M.at(t + 1.0))
        if a is not None and b is not None:
            eff.append(b - a)
    step = statistics.median(eff) if eff else None
    swaps = [t for t, what in sips if what == "HEALTH" and H.at(t - 0.001) in HEALTH_LEVELS
             and HEALTH_LEVELS.index(H.at(t - 0.001)) > HEALTH_LEVELS.index(DANGER_LINE)]
    cf = None
    if step is not None and step > 0:
        cf = Steps(None)
        bonus = 0.0
        events = sorted([(t, "set", w) for t, w in zip(M.ts, M.vs)] + [(t, "sip", None) for t in swaps])
        cur = M.init
        for t, k, w in events:
            if k == "set":
                cur = w
            else:
                bonus += step
            base = lvl(cur)
            cf.set(t, None if base is None else min(len(MANA_LEVELS) - 1, base + bonus))
        v["mana_low_s_cf"] = round(cf.time_where(t0, t1, lambda x: x is not None and x <= 1), 1)
        v["kena_avoided_cf"] = sum(1 for t in kena if (cf.at(t) or 0) >= 2)
    else:
        v["mana_low_s_cf"] = None
        v["kena_avoided_cf"] = None
    v["kena_fires"] = len(kena) if runes else None
    mannaz_after_focus = []
    for t in mannaz:
        prev = [f for f in focus if 0 <= t - f <= 4.0]
        mannaz_after_focus.append(round(t - prev[-1], 2) if prev else None)
    S["mana_cf"] = {"sip_step_levels": step, "sip_samples": len(eff), "swapped_sips": len(swaps), "danger_line": DANGER_LINE,
                    "kena": [(round(t - t0, 1), M.at(t)) for t in kena],
                    "mannaz_after_focus_s": mannaz_after_focus, "runes": _count([r for _, r in runes]),
                    "assumptions": [
                        f"Every health sip taken at H: Healthy or Full (above the danger line, {DANGER_LINE} and below keep theirs) becomes a mana sip.",
                        "A mana sip raises the prompt level by the median measured step and the gain stays (no extra drain), capped at Full.",
                        "Kena fires only at our Low or Very Low (the maintainer: 4 of 4; runewarden.md: target <= 40% mana), so a kena at a counterfactual Medium or better does not come.",
                        "The health those sips gave is not in the log (no number on 'The elixir heals and soothes you.'): their cost is counted, not priced.",
                    ]}


def _count(xs):
    d = {}
    for x in xs:
        d[x] = d.get(x, 0) + 1
    return d


# --------------------------------------------------------------------------------------------------
# The report: timeline first, health last
# --------------------------------------------------------------------------------------------------
CH_LETTER = {"eat": "e", "smoke": "s", "apply": "a", "focus": "f", "tree": "T", "sip": "p"}


def _ch_letter(ch):
    if ch in CH_LETTER:
        return CH_LETTER[ch]
    return ch[6:7].upper() if ch.startswith("class:") else "?"


def timeline_rows(S, step=10.0):
    t0, t1 = S["t0"], S["t1"]
    out = []
    uses = S["uses"]
    t = t0
    while t < t1:
        b = min(t + step, t1)
        rounds = sum(1 for c in S["casts"] if t <= c < b)
        attacks = sum(1 for p in S["packets"] if t <= p < b)
        blades = [x for x in S["detail"].get("blades", []) if t <= x["t"] < b]
        landed = sum(1 for x in blades if not x["denied"] and not x["miss"] and (x["health"] or x["affs"] or x["limb"]))
        limb = round(sum(x["limb"] for x in blades if not x["denied"]), 1)
        cures = "".join(_ch_letter(ch) * sum(1 for u in ts if t <= u < b) for ch, ts in sorted(uses.items()))
        lands = [x for x in S["landings"] if t <= x["t"] < b]
        inw = sum(1 for x in lands if x.get("in"))
        his_p = S["belief"].mean(t, b, pieces)
        our_p = S["ours"].mean(t, b, pieces)
        mana = S["mana"].at(b - 0.001) if S["mana"].ts else None
        defs = "".join(e["kind"][0].upper() for e in S["def_events"] if t <= e["t"] < b)
        out.append((round(t - t0), rounds, attacks, landed, limb, cures, len(lands), inw,
                    None if his_p is None else round(his_p, 1), None if our_p is None else round(our_p, 1), mana or "-", defs))
        t = b
    return out


def report(S):
    v, meta = S["v"], S["meta"]
    o = []
    o.append(f"=== {meta['log']}: we ({meta.get('our_class')}) vs {meta['opponent']} ({S['opp_class'] or 'class unknown'}, {S['opp_class_how']}) | "
             f"{v['outcome']} | {v['duration_s']} s | v{meta.get('version')} | his afflictions from: {S['give_source']} ===")
    o.append("")
    o.append("1. TIMING. Each row is 10 s. rounds = ours; atk = his attack packets; hit = his blades that landed; limb = his limb %;")
    o.append("   cures: e eat, s smoke, a apply, f focus, T tree, p sip, capital = class cure (F Fitness, D Dagaz, ...);")
    o.append("   land/inW = our landings and those inside his spent-channel window; pcs = lock pieces (his, ours); defences: S shield,")
    o.append("   R rebounding up, P parry change, M move.")
    o.append(f"   {'t':>4} {'rnd':>3} {'atk':>3} {'hit':>3} {'limb':>5}  {'his cures':<14} {'land':>4} {'inW':>3} {'his':>4} {'our':>4} {'mana':<9} def")
    for r in timeline_rows(S):
        o.append(f"   {r[0]:>4} {r[1]:>3} {r[2]:>3} {r[3]:>3} {r[4]:>5}  {r[5]:<14} {r[6]:>4} {r[7]:>3} {fmt(r[8]):>4} {fmt(r[9]):>4} {r[10]:<9} {r[11]}")
    o.append("")
    o.append("2. HIS RHYTHM AND CLOCKS (OURS, this fight) and the window each leaves us")
    o.append(f"   his attack packets: median gap {fmt(v['his_attack_gap_s'], 's')} (n={S['acc']['attack_interval'].get('n', 0)}); our round clock {fmt(S.get('clock'), 's')}")
    for ch, c in sorted(S["his_clocks"].items()):
        sec, src = S["channel_clocks"].get(ch, (None, ""))
        o.append(f"   {ch:<18} uses {c['uses']:>3}  min gap {fmt(c['min_gap'], 's'):>8}  median gap {fmt(c['median_gap'], 's'):>9}  busy median {fmt(c['busy_median'], 's'):>9}  window used {fmt(sec, 's')} ({src})")
    if S["landings"]:
        by = {}
        for x in S["landings"]:
            by.setdefault(x["aff"], [0, 0])
            by[x["aff"]][0] += 1
            by[x["aff"]][1] += x["in"]
        o.append(f"   our landings {v['landings']}: inside his main-channel window {v['in_window']}, outside {v['out_window']}; "
                 f"every channel he has for it spent {v['in_full_window']}")
        o.append("   per affliction (landed / inside): " + ", ".join(f"{a} {n}/{i}" for a, (n, i) in sorted(by.items(), key=lambda kv: -kv[1][0])))
    else:
        o.append(f"   our landings: {NM} (no landing lines for our class, and no tracker rows)")
    o.append("")
    o.append("3. DEFENSIVE ACTIONS, scored by timing first: shift = his next attack (or eat) after the action minus when his")
    o.append(f"   median rhythm would have sent it (+ = later), over actions taken with him in the room. {CONTROL_NOTE}.")
    o.append(f"   median attack shift: after all defences {fmt(v['def_attack_shift_s'], 's')}, after our shield {fmt(v['shield_attack_shift_s'], 's')}, "
             f"control {fmt(v['ctl_attack_shift_s'], 's')}; median eat shift after defences {fmt(v['def_eat_shift_s'], 's')}")
    kinds = {}
    for e in S["def_events"]:
        kinds.setdefault(e["kind"], []).append(e)
    o.append(f"   {'kind':<11} {'n':>3} {'atkshift':>9} {'eatshift':>9} {'atk/10s':>7} {'denied':>6} {'lock':>5} {'limb%':>6} {'offcost':>8} {'crit us':>7} {'crit him':>8} {'nohelp':>6} {'health':>7}")
    for k, es in sorted(kinds.items()):
        sh = med([e["attack_shift"] for e in es if e["attack_shift"] is not None and e["here"]])
        es_ = med([e["eat_shift"] for e in es if e["eat_shift"] is not None and e["here"]])
        cost = [e["offense_cost"] for e in es if e["offense_cost"] is not None]
        o.append(f"   {k:<11} {len(es):>3} {fmt(sh):>9} {fmt(es_):>9} {fmt(mean([e['attacks_after'] for e in es])):>7} "
                 f"{sum(e['denied'] for e in es):>6} {fmt(round(sum(e['denied_lock'] or 0 for e in es), 1)) if S['lock_per_blade'] is not None else NM:>5} "
                 f"{fmt(round(sum(e['denied_limb'] or 0 for e in es), 1)):>6} {fmt(round(sum(cost), 1)) if cost else NM:>8} "
                 f"{sum(1 for e in es if e['crit_ours']):>7} {sum(1 for e in es if e['crit_his']):>8} {sum(1 for e in es if e['no_help']):>6} "
                 f"{fmt(sum(e['denied_health'] or 0 for e in es)) if S['acc']['reached'] else NM:>7}")
    if S["def_events"]:
        shield = [e for e in S["def_events"] if e["kind"] == "shield"]
        for e in shield:
            o.append(f"     shield at {round(e['t'] - S['t0'], 1)} s (row {e['row']}): next attack shift {fmt(e['attack_shift'], 's')}, "
                     f"{e['attacks_after']} attacks in 10 s, took {e['denied']} blade(s), offense cost {fmt(e['offense_cost'], 's')}"
                     f"{', at OUR critical point' if e['crit_ours'] else ''}{', at HIS critical point' if e['crit_his'] else ''}"
                     f"{', no help: ' + e.get('why_no_help', '') if e['no_help'] else ''}")
    rd = _count([r["cmd"] for r in S["refused_def"]])
    o.append(f"   refused defences {v['def_refused']}" + (f" ({', '.join(f'{c} x{n}' for c, n in rd.items())})" if rd else "") +
             f"; other refusals {v['refused_other']} (offence or a command the log cannot tell)")
    o.append("")
    o.append("4. LOCKS. Critical point = one piece from the next lock; converted = the lock completed within "
             f"{CRIT_FOLLOW:g} s.")
    o.append(f"   on him (learner): mean pieces {fmt(v['his_pieces_mean'])}, softlock {fmt(v['his_softlock_s'], 's')}, hardlock {fmt(v['his_hardlock_s'], 's')}, "
             f"truelock {fmt(v['his_truelock_s'], 's')}; tracker softlock {fmt(v['his_softlock_s_tracker'], 's')}; critical {fmt(v['crit_his'])}, converted {fmt(v['crit_his_done'])}")
    o.append(f"   on us (GMCP):   mean pieces {fmt(v['our_pieces_mean'])}, softlock {fmt(v['our_softlock_s'], 's')}, hardlock {fmt(v['our_hardlock_s'], 's')}, "
             f"truelock {fmt(v['our_truelock_s'], 's')}; critical {fmt(v['crit_ours'])}, converted {fmt(v['crit_ours_done'])}")
    o.append("")
    o.append(f"5. OFFENSE: rounds {fmt(v['rounds_sent'])} of {fmt(v['rounds_possible'])} possible at {fmt(v['round_clock_s'], 's')} (uptime {fmt(v['offense_uptime'])}). "
             f"Wasted landings: already on {fmt(v['wasted_on'])}, cured within {FAST_CURE} s {fmt(v['wasted_fast'])}, "
             f"sent into a ready cure {fmt(v['wasted_ready'])} (offense {fmt(v['wasted_ready_cost_s'], 's')}).")
    if S["landings"]:
        rd, only_sip = {}, 0
        for x in S["landings"]:
            if x.get("ready"):
                d = rd.setdefault(x["aff"], [0, {}])
                d[0] += 1
                for ch in x["ready"]:
                    d[1][ch] = d[1].get(ch, 0) + 1
                only_sip += x["ready"] == ["sip"]
        if rd:
            o.append("   into a ready cure, per affliction (n: ready channels): " + "; ".join(
                f"{a} {n}: " + ",".join(f"{ch} {k}" for ch, k in sorted(chs.items(), key=lambda kv: -kv[1]))
                for a, (n, chs) in sorted(rd.items(), key=lambda kv: -kv[1][0])))
            o.append(f"   of those, ready only through sip: {only_sip} ({S['ready_note']})")
    o.append("   gaps: " + ", ".join(f"{_MEASURE[k]['name'].split(': ', 1)[-1]} {fmt(v[k], 's')}" for k in
                                     ("gap_no_target_s", "gap_prone_s", "gap_paralysis_s", "gap_other_aff_s", "gap_defence_s", "gap_baleq_s", "gap_free_s")))
    o.append(f"   his cures {fmt(v['his_cures'])}: " + ", ".join(f"{ch} {c['uses']}" for ch, c in sorted(S["his_clocks"].items())))
    o.append("")
    o.append("6. REBOUNDING (attacking costs it; measured anyway)")
    o.append(f"   lost to our own act {fmt(v['reb_self_drops'])} times, {fmt(v['reb_lost_s'], 's')} without the aura after them; it still forced "
             f"{fmt(v['reb_razes'])} razes and {fmt(v['reb_rebounds'])} rebounds; rebounding smokes {len(S['reb_smokes'])}, smoke balance {fmt(v['reb_smoke_s'], 's')}, "
             f"smoke-curable afflictions waiting on us meanwhile {fmt(v['reb_smoke_blocked_s'], 'aff-s')}")
    rh = S["rebound_hold"]
    o.append(f"   REBOUND HOLD (MODEL; HOLD_WINDOW {rh['hold_window']} s from 006_Rebound_Hold.lua, off in this fight):")
    if not S["acc"].get("opponent_rows"):
        o.append(f"     {NM} (no row of the log names him)")
    else:
        o.append(f"     A as coded: {rh['A']['holds']} holds, delay {rh['A']['delay_s']} s ({fmt(rh['A']['rounds_lost'])} rounds), blades met {rh['A']['blades']}")
        o.append(f"     B hold while up: {rh['B']['holds']} holds, delay {rh['B']['delay_s']} s ({fmt(rh['B']['rounds_lost'])} rounds), blades denied {rh['B']['blades']} "
                 f"(limb {fmt(rh['B']['limb_pct'], '%')}, lock pieces {fmt(rh['B']['lock_pieces'])}, health {fmt(rh['B']['health'])}); net {fmt(rh['B']['blades_per_round'])} blades per round lost")
        for a in rh["assumptions"]:
            o.append("     - " + a)
    o.append("")
    mc = S.get("mana_cf")
    o.append("7. MANA (a lock piece: kena gives impatience at low mana)")
    if mc:
        o.append(f"   our mana at Low/Very Low {fmt(v['mana_low_s'], 's')}; runes of his: {mc['runes']}; kena at (s, our mana): {mc['kena']}")
        o.append(f"   mannaz after our FOCUS (s): {mc['mannaz_after_focus_s']}")
        o.append(f"   MODEL, sip mana instead of health above the danger line ({DANGER_LINE} and below keep health): {mc['swapped_sips']} sips swapped, "
                 f"one mana sip = {fmt(mc['sip_step_levels'])} level(s) (n={mc['sip_samples']}); Low/Very Low would be {fmt(v['mana_low_s_cf'], 's')}; "
                 f"kena avoided {fmt(v['kena_avoided_cf'])} of {fmt(v['kena_fires'])}")
        for a in mc["assumptions"]:
            o.append("     - " + a)
    else:
        o.append(f"   {NM} (no mana word in the prompts)")
    o.append("")
    f = S["falcon"]
    o.append("8. HIS FALCON and DISLOYALTY")
    o.append(f"   falcon: {fmt(v['falcon_lines_per_min'], 'lines/min')}, {fmt(v['falcon_dmg_per_min'], 'health/min')}; last 30 s {fmt(f['last30_lines_per_min'], 'lines/min')}, "
             f"{fmt(f['last30_dmg_per_min'], 'health/min')}")
    o.append(f"   disloyalty, if it stuck (MODEL: the falcon turns on him at the same rate): {fmt(f['per_second'])} health/s off us and the same onto him, "
             f"per second of uptime")
    o.append("   data gaps: DISFIGURE cost (abadmin.json id 140: 3.00 s of equilibrium BASE, Necromancy; ours x0.85 untested), "
             "disloyalty's cure (afflictions.json: smoke valerian/realgar, so asthma guards it), its duration (not in kb)")
    o.append("")
    o.append("9. DAMAGE (health last)")
    o.append(f"   taken: his blades {fmt(v['dmg_his'])}, falcon {fmt(v['dmg_falcon'])}, other creatures {fmt(v['dmg_other_creature'])}, "
             f"bleeding {fmt(v['dmg_bleed'])}, other {fmt(v['dmg_unattributed'])}; dealt: {NM}; his mana: {NM}")
    o.append("")
    o.extend(parry_report(S))
    return "\n".join(o)


def parry_report(S):
    v = S["v"]
    o = ["10. LIMB PREP, PARRY, BYPASS AND HIS RESPONSE (the maintainer, 2026-12-16; MODEL of ours: tools/parry_sim.py)"]
    if not S.get("swings") or not any(s["limb"] for s in S["swings"]):
        o.append(f"   {NM} (no aimed blade line of his)")
        return o
    o.append(f"   his landed limb hits {fmt(v['limb_hits'])} at {fmt(v['limb_hit_pct'], '%')} each; first limb one hit from break after "
             f"{fmt(v['prep_first_s'], 's')} ({fmt(v['prep_first_limb'])}, {fmt(v['prep_first_swings'])} aimed swings); "
             f"limbs brought there {fmt(v['prep_entries'])}; breaks {fmt(v['limb_breaks'])}")
    t0 = S["t0"]
    o.append("   prep timeline (hits-to-break per limb after each change of the lowest; 002's formula):")
    low = None
    for p in S["prep"]:
        lo = min(p["hits"].values())
        if lo != low or p.get("entered"):
            hs = " ".join(f"{l.replace('left ', 'L').replace('right ', 'R')}={h}" for l, h in p["hits"].items() if p["dmgs"][l] > 0 or l == p["limb"])
            o.append(f"     {p['t'] - t0:7.1f}s {p['limb']:<9} {p['dmg']:6.1f}%  {hs}" + (f"   ONE HIT FROM BREAK: {', '.join(p['entered'])}" if p.get("entered") else ""))
            low = lo
    o.append(f"   parry: {fmt(v['parry_cover'])} of his aimed blades went into our parried limb; parried {fmt(v['parry_parried'])}; "
             f"success there {fmt(v['parry_rate'])}; landed there with paralysis on us {fmt(v['parry_failed_para'])}, without {fmt(v['parry_failed_other'])}")
    o.append("   our parry time per limb (s): " + ", ".join(f"{l} {s}" for l, s in S["parry_time"].items() if s) +
             f"; on a leg {fmt(v['parry_leg_share'])}")
    tg = S["response"]["targets"]
    o.append("   his aimed swings per limb: " + ", ".join(f"{l} {n}" for l, n in sorted(tg.items(), key=lambda kv: -kv[1])) +
             f"; unaimed swings {S['response']['unaimed_swings']}")
    o.append(f"   bypass lines {fmt(v['bypass_lines'])} ({fmt(v['bypass_at_parry'])} before a blade at the parried limb; nausea on us at "
             f"{fmt(v['bypass_nausea_share'])} of them); our nausea uptime {fmt(v['nausea_uptime'])}; his aimed swings with our parry shut "
             f"(nausea or paralysis on us) {fmt(v['parry_blocked_share'])}, paralysis alone {fmt(S['para_share'])}")
    for k, word in (("parried", "after a PARRIED swing"), ("hit", "after a LANDED swing"), ("bypassed", "after a BYPASSED swing")):
        d = S["response"]["after"][k]
        if d["n"]:
            o.append(f"   {word:<24} n={d['n']:<3} same {d['same_p']}, mirror {d['mirror_p']}, other {d['other_p']}; next limb "
                     + ", ".join(f"{l} {n}" for l, n in sorted(d["to"].items(), key=lambda kv: -kv[1])))
    ip = S["response"]["into_parry"]
    o.append(f"   his next aimed swing went at the limb we parried then: {ip['at_parry']} of {ip['n']}")
    return o


def events_text(S):
    t0 = S["t0"]
    ev = [(c, "our round") for c in S["casts"]]
    ev += [(p, "his attack") for p in S["packets"]]
    ev += [(u, f"his {ch}") for ch, ts in S["uses"].items() for u in ts]
    ev += [(x["t"], f"we give {x['aff']}{' (in window: ' + ','.join(x['spent']) + ')' if x.get('spent') else ''}{' WASTED (on)' if x['on'] else ''}") for x in S["landings"]]
    ev += [(e["t"], f"DEFENCE {e['kind']} shift {fmt(e['attack_shift'])} denied {e['denied']}") for e in S["def_events"]]
    return "\n".join(f"{round(t - t0, 3):>9.3f}  {what}" for t, what in sorted(ev))


def measures_text():
    o = ["MEASURES (built)", f"{'id':<24} {'unit':<11} {'added':<10} name: formula [source rows] | why | asked by"]
    for m in MEASURES:
        o.append(f"{m['id']:<24} {m['unit']:<11} {m['added']:<10} {m['name']}: {m['formula']} [{m['source']}] | {m['reason']} | {m['asked_by']}")
    o += ["", "PROPOSED (not built yet)", f"{'id':<24} {'added':<10} why | needs | asked by"]
    for p in PROPOSED:
        o.append(f"{p['id']:<24} {p['added']:<10} {p['reason']} | needs: {p['needs']} | {p['asked_by']}")
    o += ["", "How to add one: see the comment above MEASURES in tools/pvp_scorecard.py. After each fight analysis, every "
          "correction from the maintainer becomes a measure or a PROPOSED row."]
    return "\n".join(o)


# --------------------------------------------------------------------------------------------------
# The CSV and the trend
# --------------------------------------------------------------------------------------------------
CSV_HEAD = ["log", "started", "opponent", "opp_class", "our_class", "version", "tool_version", "scored_at"] + MEASURE_KEYS


def csv_row(S):
    meta, v = S["meta"], S["v"]
    row = {"log": meta["log"], "started": meta.get("started") or "", "opponent": meta["opponent"],
           "opp_class": S["opp_class"] or "", "our_class": meta.get("our_class") or "", "version": meta.get("version") or "",
           "tool_version": TOOL_VERSION, "scored_at": datetime.datetime.now().isoformat(timespec="seconds")}
    for k in MEASURE_KEYS:
        row[k] = NM if v.get(k) is None else v[k]
    return row


def default_csv_error(data_dir, exists=os.path.isdir):
    """Why the default folder cannot be used, or None. Only the built-in default is checked: its drive must
    exist (on Linux, or a machine without D:, "D:/..." would become a relative folder named "D:")."""
    drive, _ = os.path.splitdrive(data_dir)
    root = drive + "/" if drive else None
    if data_dir == DEFAULT_DATA_DIR and (root is None or not exists(root)):
        return (f"pvp_scorecard: the default CSV folder {DEFAULT_DATA_DIR} needs the drive D:, and it does not exist here. "
                "Set LEVI_PVP_DIR or pass --csv <file>.")
    return None


def write_csv(rows_by_log, path):
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=CSV_HEAD, extrasaction="ignore")
        w.writeheader()
        for r in sorted(rows_by_log.values(), key=lambda r: (r.get("started") or "", r.get("log") or "")):
            w.writerow(r)
    os.replace(tmp, path)


def read_csv(path):
    if not os.path.exists(path):
        return {}
    with open(path, encoding="utf-8", newline="") as f:
        return {r.get("log") or f"row {i}": r for i, r in enumerate(csv.DictReader(f), 1)}


def update_csv(scored, path):
    """One row per fight: a log scored again replaces its row."""
    rows = read_csv(path)
    for S in scored:
        rows[S["meta"]["log"]] = csv_row(S)
    write_csv(rows, path)
    return len(rows)


def _num(x):
    try:
        return float(x)
    except (TypeError, ValueError):
        return None


TREND_COLS = [("offense_uptime", "uptime"), ("his_softlock_s", "his soft s"), ("our_softlock_s", "our soft s"),
              ("in_window", "inW"), ("landings", "land"), ("def_attack_shift_s", "def shift"), ("ctl_attack_shift_s", "ctl shift"),
              ("falcon_dmg_per_min", "falcon/min")]


def trend_text(path):
    rows = list(read_csv(path).values())
    if not rows:
        return f"No scorecard rows in {path}. Run: python -B tools/pvp_scorecard.py --all"
    o = [f"Trend from {path}: {len(rows)} fights. Means over fights where the measure was measured (n in brackets)."]
    for key, label in (("our_class", "our class"), ("opponent", "opponent"), ("opp_class", "his class")):
        o.append("")
        o.append(f"By {label}:")
        o.append(f"  {'group':<14} {'fights':>6} {'W-L-?':>8} {'min':>6} " + " ".join(f"{h:>12}" for _, h in TREND_COLS))
        groups = {}
        for r in rows:
            groups.setdefault(r.get(key) or "?", []).append(r)
        for g, rs in sorted(groups.items(), key=lambda kv: -len(kv[1])):
            w = sum(1 for r in rs if r.get("outcome") == "win")
            lo = sum(1 for r in rs if r.get("outcome") == "loss")
            mins = mean([x / 60 for x in (_num(r.get("duration_s")) for r in rs) if x is not None])
            cells = []
            for k, _ in TREND_COLS:
                xs = [x for x in (_num(r.get(k)) for r in rs) if x is not None]
                cells.append(f"{fmt(mean(xs)) + ' (' + str(len(xs)) + ')' if xs else NM:>12}")
            o.append(f"  {g[:14]:<14} {len(rs):>6} {f'{w}-{lo}-{len(rs) - w - lo}':>8} {fmt(mins):>6} " + " ".join(cells))
    return "\n".join(o)


# --------------------------------------------------------------------------------------------------
def score_paths(paths, layers, pooled_clock=False):
    loaded = []
    for p in paths:
        if not os.path.isfile(p):
            print(f"{p}: no such file; skipped", file=sys.stderr)
            continue
        meta, rows = read_log(p)
        if not meta["opponent"] or not rows:
            print(f"{p}: no opponent or no rows; skipped", file=sys.stderr)
            continue
        loaded.append((meta, rows))
    if pooled_clock:
        by_name = {}
        for meta, rows in loaded:
            by_name.setdefault(meta["opponent"], []).append((meta, rows))
        om.measure_clocks(layers, by_name)
    out = []
    for meta, rows in loaded:
        clk = layers.clock_of.get(meta.get("our_class"), (None,))[0] if pooled_clock else None
        out.append(score_fight(meta, rows, layers, clock=clk))
    return out


def main(argv=None):
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("logs", nargs="*")
    ap.add_argument("--all", action="store_true", help="score every log in kb/raw/logs/ours and update the CSV")
    ap.add_argument("--append", action="store_true", help="update the CSV with the logs given")
    ap.add_argument("--trend", action="store_true", help="print the CSV per our class, opponent and his class")
    ap.add_argument("--measures", action="store_true", help="print the measure table")
    ap.add_argument("--events", action="store_true", help="also print every event in time order")
    ap.add_argument("--json", action="store_true")
    ap.add_argument("--csv", default=None, help=f"the CSV (default {DATA_DIR}/{CSV_NAME}; env LEVI_PVP_DIR moves the folder)")
    ap.add_argument("--quiet", action="store_true", help="with --all/--append: one line per fight")
    a = ap.parse_args(argv)
    csv_path = a.csv or os.path.join(DATA_DIR, CSV_NAME)
    writes = a.all or a.append
    if not a.csv and (writes or a.trend) and not a.measures:
        err = default_csv_error(DATA_DIR)
        if err:
            print(err, file=sys.stderr)
            return 2
    if a.measures:
        print(measures_text())
        return 0
    if a.trend and not a.logs and not a.all:
        print(trend_text(csv_path))
        return 0
    paths = sorted(glob.glob(os.path.join(OURS_DIR, "*.log"))) if a.all else a.logs
    if not paths:
        ap.print_help()
        return 2
    layers = om.Layers()
    scored = score_paths(paths, layers, pooled_clock=a.all)
    if a.json:
        print(json.dumps([{"log": S["meta"]["log"], "opp_class": S["opp_class"], "measures": S["v"],
                           "rebound_hold": S["rebound_hold"], "mana": S.get("mana_cf"), "falcon": S["falcon"]} for S in scored],
                         indent=1, default=str))
    elif a.all or a.quiet:
        for S in scored:
            v = S["v"]
            print(f"{S['meta']['log']:<40} {v['outcome']:<28} {v['duration_s']:>7} s  uptime {fmt(v['offense_uptime']):>12}  "
                  f"his softlock {fmt(v['his_softlock_s']):>12}  our softlock {fmt(v['our_softlock_s']):>12}")
    else:
        for S in scored:
            print(report(S))
            if a.events:
                print("\nEVENTS\n" + events_text(S))
            print()
    if writes and not scored:
        print(f"pvp_scorecard: no fight scored: every log given ({len(paths)}) was skipped; {csv_path} not changed.",
              file=sys.stderr)
        return 1
    if writes:
        n = update_csv(scored, csv_path)
        print(f"\n{len(scored)} fight(s) scored; {csv_path} holds {n} row(s).")
    if a.trend:
        print("\n" + trend_text(csv_path))
    return 0


if __name__ == "__main__":
    sys.exit(main())
