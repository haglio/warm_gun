from __future__ import annotations

import json
import subprocess
import sys
from urllib.parse import unquote

def _result(said: str) -> dict:
    try:
        return json.loads(said)["result"]
    except (ValueError, KeyError, TypeError):
        return {}


def device(listed: str) -> str:
    found = _result(listed).get("devices", [])
    return found[0]["identifier"] if found else ""


def locked(lock_state: str) -> bool:
    return _result(lock_state).get("passcodeRequired") is not False


def installed_at(listed: str) -> str:
    found = _result(listed).get("apps", [])
    return found[0].get("url", "") if found else ""


def runs(processes: str, app: str) -> bool:
    return bool(app) and any(unquote(process.get("executable", "")).startswith(unquote(app))
                             for process in _result(processes).get("runningProcesses", []))


def shipped(built_from_beyond_main: list[str], on_main: set[str]) -> bool:
    return all(subject in on_main for subject in built_from_beyond_main)


def _subjects(*revisions: str) -> list[str]:
    said = subprocess.run(["git", "log", "--format=%s", *revisions], capture_output=True, text=True, check=True)
    return said.stdout.splitlines()


def main(arguments: list[str]) -> int:
    asked = arguments[0]
    if asked == "shipped":
        try:
            return 0 if shipped(_subjects(f"HEAD..{arguments[1]}"), set(_subjects("HEAD"))) else 1
        except subprocess.CalledProcessError:
            return 1
    if asked in ("device", "installed-at"):
        print({"device": device, "installed-at": installed_at}[asked](sys.stdin.read()))
        return 0
    if asked == "running":
        return 0 if runs(sys.stdin.read(), arguments[1]) else 1
    return 0 if locked(sys.stdin.read()) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
