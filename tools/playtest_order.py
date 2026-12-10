"""Give a steered robot an order, and optionally a line to say, in a live playtest.

    python tools/playtest_order.py SESSION_DIR NAME [--goal GOAL] [--say "text"]

GOAL is one of:
    roam                 back to its own judgement
    pickup:<kind>        nearest pickup of that kind: opiagun, tonometer, astigmatism, gatling,
                         cannon, compliance, glasses, contacts, health, eyedrops
    goto:<x>,<z>         a spot on the floor, in the same coordinates the state reports
    hunt:<player name>   go to wherever that player is
    hold                 stay put
    station:<kind>       kiosk, prk or lasik

The robot still fights whatever it sees, and a robot with no vision aid goes
for one first. The line it says shows in every player's feed (90 characters).
The game picks orders up within about two seconds.
"""
import argparse
import json
import os
import time


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("session")
    ap.add_argument("name")
    ap.add_argument("--goal", default="")
    ap.add_argument("--say", default="")
    a = ap.parse_args()
    path = os.path.join(a.session, "directives.json")
    lock = path + ".lock"
    # Several observers write this one file: take turns.
    for _ in range(50):
        try:
            fd = os.open(lock, os.O_CREAT | os.O_EXCL | os.O_WRONLY)
            os.close(fd)
            break
        except FileExistsError:
            if time.time() - os.path.getmtime(lock) > 5:
                os.remove(lock)
            time.sleep(0.1)
    try:
        data = {}
        if os.path.exists(path):
            try:
                with open(path, encoding="utf-8") as f:
                    data = json.load(f)
            except ValueError:
                data = {}
        seq = int(data.get(a.name, {}).get("seq", 0)) + 1
        data[a.name] = {"seq": seq, "goal": a.goal, "say": a.say}
        tmp = path + ".tmp"
        with open(tmp, "w", encoding="utf-8") as f:
            json.dump(data, f)
        os.replace(tmp, path)
        print(json.dumps({"ok": True, "name": a.name, "seq": seq, "goal": a.goal, "say": a.say}))
    finally:
        if os.path.exists(lock):
            os.remove(lock)


if __name__ == "__main__":
    main()
