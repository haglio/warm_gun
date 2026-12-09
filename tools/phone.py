from __future__ import annotations

import json
import sys
from urllib.parse import unquote

APP = "Warm Gun.app"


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


def runs_warm_gun(processes: str) -> bool:
    return any(f"/{APP}/" in unquote(process.get("executable", ""))
               for process in _result(processes).get("runningProcesses", []))


def main(arguments: list[str]) -> int:
    asked = arguments[0]
    if asked == "device":
        print(device(sys.stdin.read()))
        return 0
    answer = {"locked": locked, "running": runs_warm_gun}[asked](sys.stdin.read())
    return 0 if answer else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
