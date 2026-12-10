from __future__ import annotations

import json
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


def main(arguments: list[str]) -> int:
    asked = arguments[0]
    if asked in ("device", "installed-at"):
        print({"device": device, "installed-at": installed_at}[asked](sys.stdin.read()))
        return 0
    if asked == "running":
        return 0 if runs(sys.stdin.read(), arguments[1]) else 1
    return 0 if locked(sys.stdin.read()) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
