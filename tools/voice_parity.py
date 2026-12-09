import ast
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SWIFT_WORDS = ROOT / "WarmGunKit/Sources/WarmGunKit/VoiceCommands.swift"
FUNESTRA_TAG = "v0.1.1199"
FUNESTRA_WORDS = "funestra/said_to_a_funestra.py"
FUNESTRA_SPELLINGS = "funestra/as_he_reads_it.py"

SWIFT_COMMAND_FOR_VERB = {
    "next": ".next",
    "prev": ".previous",
    "trash": ".trash",
    "lock_on": ".lock",
    "lock_off": ".unlock",
    "latest": ".latest",
    "shuffle": ".shuffle",
    "action_loop": ".loop(.action)",
    "seed_loop": ".loop(.seed)",
    "no_loop": ".loop(.all)",
    "no_filter": ".noFilter",
    "lock_action": ".actionOnScreen",
}

WARM_GUN_MEANS_OTHERWISE = {
    "action": "the Action button's label, which loops by action",
    "seed": "the Seed button's label, which loops by seed",
    "scene": "Warm Gun has no action to step through",
    "all": "the All button's label",
}

SAY = re.compile(r'^\s*(?:if [^{]*\{\s*)?say\((\.\w+(?:\(\.\w+\))?),\s*(.*)\)')
PHRASE = re.compile(r'"([^"]+)"')
SPELLING = re.compile(r'^\s*\("([^"]+)", "([^"]+)"\),')


def swift_words(text):
    said = {}
    for line in text.splitlines():
        found = SAY.match(line)
        if found:
            for phrase in PHRASE.findall(found.group(2)):
                said[phrase] = found.group(1)
    return said


def swift_spellings(text):
    return dict(SPELLING.findall(line)[0] for line in text.splitlines() if SPELLING.match(line))


def funestra_words(source):
    said = {}
    for node in ast.walk(ast.parse(source)):
        if isinstance(node, ast.Call) and getattr(node.func, "id", None) == "_say":
            values = [arg.value for arg in node.args if isinstance(arg, ast.Constant)]
            if len(values) == len(node.args):
                said.update(dict.fromkeys(values[1:], values[0]))
    return said


def funestra_spellings(source):
    for node in ast.walk(ast.parse(source)):
        if isinstance(node, ast.Assign) and getattr(node.targets[0], "id", "") == "_AS_VOSK_HEARS_IT_AND_AS_HE_READS_IT":
            return {key.value: value.value for key, value in zip(node.value.keys, node.value.values)
                    if isinstance(key, ast.Constant) and isinstance(value, ast.Constant)}
    return {}


def disagreements(swift_text, funestra_words_source, funestra_spellings_source):
    ours, theirs = swift_words(swift_text), funestra_words(funestra_words_source)
    found = []
    for phrase, verb in sorted(theirs.items()):
        wanted = SWIFT_COMMAND_FOR_VERB.get(verb)
        if wanted and phrase not in WARM_GUN_MEANS_OTHERWISE and ours.get(phrase) != wanted:
            found.append(f'Funestra hears "{phrase}" as {verb}; Warm Gun has {ours.get(phrase, "nothing")}')
    for phrase, command in sorted(ours.items()):
        if phrase in WARM_GUN_MEANS_OTHERWISE:
            continue
        if command in SWIFT_COMMAND_FOR_VERB.values() and SWIFT_COMMAND_FOR_VERB.get(theirs.get(phrase)) != command:
            found.append(f'Warm Gun hears "{phrase}" as {command}; Funestra has {theirs.get(phrase, "nothing")}')
    our_spellings, their_spellings = swift_spellings(swift_text), funestra_spellings(funestra_spellings_source)
    for heard, read in sorted(their_spellings.items()):
        if any(heard in phrase.split(" ") or heard in phrase for phrase in ours) and our_spellings.get(heard) != read:
            found.append(f'Funestra shows "{heard}" as "{read}"; Warm Gun shows it as "{our_spellings.get(heard, heard)}"')
    return found


def funestra_source(path):
    checkout = os.environ.get("FUNESTRA_SOURCE")
    if checkout:
        return (Path(checkout) / path).read_text(encoding="utf-8")
    family = ROOT.parent if (ROOT / ".git").is_dir() else Path(subprocess.check_output(
        ["git", "-C", str(ROOT), "rev-parse", "--path-format=absolute", "--git-common-dir"], text=True).strip()).parent.parent
    return subprocess.check_output(["git", "-C", str(family / "funestra"), "show", f"{FUNESTRA_TAG}:{path}"], text=True)


def main():
    found = disagreements(SWIFT_WORDS.read_text(encoding="utf-8"),
                          funestra_source(FUNESTRA_WORDS), funestra_source(FUNESTRA_SPELLINGS))
    for line in found:
        print(line)
    print(f"spoken words off Funestra {FUNESTRA_TAG}: {len(found)}")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
