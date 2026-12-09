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
FUN_TIME_COMMIT = "dbae3f3228b2dc4c2bce9f90e7fde83fd724da1f"
FUN_TIME_WORDS = "fun_time/voice_commands.py"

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
    "favorites_on": ".favorites(true)",
    "favorites_off": ".favorites(false)",
    "pause": ".pause",
    "relief_omnipause": ".pause",
    "play": ".play",
    "genau_activate": ".flicks(true)",
    "kino_activate": ".flicks(false)",
    "voice_off": ".voiceOff",
    "quit": ".quit",
}

WARM_GUN_MEANS_OTHERWISE = {
    "action": "the Action button's label, which loops by action",
    "seed": "the Seed button's label, which loops by seed",
    "scene": "Warm Gun has no action to step through",
    "all": "the All button's label",
    "favorites": "the Favorites button's label, which turns it on or off as a press does",
}

SAY = re.compile(r'^\s*(?:if [^{]*\{\s*)?say\((\.\w+(?:\([^()]*\))?),\s*(.*)\)')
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


def module_constants(tree):
    found = {}
    for node in tree.body:
        target = node.targets[0] if isinstance(node, ast.Assign) else getattr(node, "target", None)
        if isinstance(target, ast.Name) and getattr(node, "value", None) is not None:
            value = evaluate(node.value, found)
            if value is not None:
                found[target.id] = value
    return found


def evaluate(node, env):
    if isinstance(node, ast.Constant):
        return node.value
    if isinstance(node, ast.Name):
        return env.get(node.id)
    if isinstance(node, ast.Tuple):
        values = [evaluate(item, env) for item in node.elts]
        return None if None in values else tuple(values)
    if isinstance(node, ast.JoinedStr):
        parts = [evaluate(part.value if isinstance(part, ast.FormattedValue) else part, env) for part in node.values]
        return None if None in parts else "".join(str(part) for part in parts)
    return None


def expansions(generators, env):
    if not generators:
        yield env
        return
    first, rest = generators[0], generators[1:]
    for value in evaluate(first.iter, env) or ():
        yield from expansions(rest, {**env, first.target.id: value})


def funestra_words(source):
    tree = ast.parse(source)
    constants = module_constants(tree)
    said = {}

    def say(call, env):
        values = [evaluate(arg, env) for arg in call.args]
        if values and None not in values:
            said.update(dict.fromkeys(values[1:], values[0]))

    for node in tree.body:
        if isinstance(node, ast.Expr) and getattr(node.value.func, "id", None) == "_say":
            say(node.value, constants)
        elif isinstance(node, ast.For) and isinstance(node.target, ast.Name):
            for value in evaluate(node.iter, constants) or ():
                for inner in node.body:
                    if isinstance(inner, ast.Expr) and getattr(getattr(inner.value, "func", None), "id", None) == "_say":
                        say(inner.value, {**constants, node.target.id: value})
    return said


def fun_time_words(source):
    tree = ast.parse(source)
    constants = module_constants(tree)
    said = {}
    for node in ast.walk(tree):
        if isinstance(node, ast.AnnAssign) and getattr(node.target, "id", None) == "commands" \
                and isinstance(node.value, ast.Dict):
            for key, value in zip(node.value.keys, node.value.values):
                if key is not None:
                    phrase, verb = evaluate(key, constants), evaluate(value, constants)
                    if phrase is not None and verb is not None:
                        said[phrase] = verb
                elif isinstance(value, ast.DictComp):
                    for env in expansions(value.generators, constants):
                        phrase, verb = evaluate(value.key, env), evaluate(value.value, env)
                        if phrase is not None and verb is not None:
                            said[phrase] = verb
    return said


def funestra_spellings(source):
    for node in ast.walk(ast.parse(source)):
        if isinstance(node, ast.Assign) and getattr(node.targets[0], "id", "") == "_AS_VOSK_HEARS_IT_AND_AS_HE_READS_IT":
            return {key.value: value.value for key, value in zip(node.value.keys, node.value.values)
                    if isinstance(key, ast.Constant) and isinstance(value, ast.Constant)}
    return {}


def disagreements(swift_text, funestra_words_source, funestra_spellings_source, fun_time_source=""):
    ours = swift_words(swift_text)
    theirs = {**(fun_time_words(fun_time_source) if fun_time_source else {}), **funestra_words(funestra_words_source)}
    found = []
    for phrase, verb in sorted(theirs.items()):
        wanted = SWIFT_COMMAND_FOR_VERB.get(verb)
        if wanted and phrase not in WARM_GUN_MEANS_OTHERWISE and ours.get(phrase) != wanted:
            found.append(f'Fun Time hears "{phrase}" as {verb}; Warm Gun has {ours.get(phrase, "nothing")}')
    our_spellings = swift_spellings(swift_text)
    for phrase, command in sorted(ours.items()):
        if phrase in WARM_GUN_MEANS_OTHERWISE:
            continue
        as_read = phrase
        for heard, read in our_spellings.items():
            as_read = as_read.replace(heard, read)
        if command in SWIFT_COMMAND_FOR_VERB.values() \
                and command not in (SWIFT_COMMAND_FOR_VERB.get(theirs.get(phrase)), SWIFT_COMMAND_FOR_VERB.get(theirs.get(as_read))):
            found.append(f'Warm Gun hears "{phrase}" as {command}; Fun Time has {theirs.get(phrase, "nothing")}')
    their_spellings = funestra_spellings(funestra_spellings_source)
    for heard, read in sorted(their_spellings.items()):
        if any(heard in phrase.split(" ") or heard in phrase for phrase in ours) and our_spellings.get(heard) != read:
            found.append(f'Funestra shows "{heard}" as "{read}"; Warm Gun shows it as "{our_spellings.get(heard, heard)}"')
    return found


def sibling_source(repo, revision, path):
    checkout = os.environ.get(f"{repo.upper()}_SOURCE")
    if checkout:
        return (Path(checkout) / path).read_text(encoding="utf-8")
    family = Path(subprocess.check_output(
        ["git", "-C", str(ROOT), "rev-parse", "--path-format=absolute", "--git-common-dir"], text=True).strip()).parent.parent
    return subprocess.check_output(["git", "-C", str(family / repo), "show", f"{revision}:{path}"], text=True)


def main():
    found = disagreements(SWIFT_WORDS.read_text(encoding="utf-8"),
                          sibling_source("funestra", FUNESTRA_TAG, FUNESTRA_WORDS),
                          sibling_source("funestra", FUNESTRA_TAG, FUNESTRA_SPELLINGS),
                          sibling_source("fun_time", FUN_TIME_COMMIT, FUN_TIME_WORDS))
    for line in found:
        print(line)
    print(f"spoken words off Fun Time's: {len(found)}")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
