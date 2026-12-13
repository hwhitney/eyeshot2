"""Follow a live Eye-Shot playtest session (see src/dev/playtest.gd).

    python tools/playtest_tail.py SESSION_DIR --role ROLE --after N [--wait 25]

Blocks until the session has events past line N (or --wait seconds pass), then
prints one JSON object and exits:

    cursor    pass this back as --after next time
    started   false until the game has begun writing
    ended     true once the game has closed the session
    clock     seconds since the session started
    events    what happened, already cut down to what the role cares about
    you       (robot roles) your robot's latest state
    others    everyone else's latest state, briefly
    frames    new picture files for the role, as absolute paths (view them with Read)

ROLE is one of:
    bot:NAME   one steered robot: everything it did or had done to it, and its eye-view frames
    sound      every event that would make a noise, with counts, and no pictures
    light      the lighting ghost's frames and where each was taken, plus the human player's own screen (view_*)
    all        everything (for whoever is coordinating)
"""
import argparse
import json
import os
import sys
import time

NOISY = {"attack", "hit", "death", "respawn", "aid", "pickup", "reload", "boom", "exam", "round", "order"}


def read(path, after):
    if not os.path.exists(path):
        return [], after
    with open(path, encoding="utf-8") as f:
        lines = f.read().splitlines()
    out = []
    for line in lines[after:]:
        try:
            out.append(json.loads(line))
        except ValueError:
            pass                      # a line still being written
    return out, len(lines)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("session")
    ap.add_argument("--role", default="all")
    ap.add_argument("--after", type=int, default=0)
    ap.add_argument("--wait", type=float, default=25.0)
    a = ap.parse_args()
    path = os.path.join(a.session, "events.jsonl")
    deadline = time.time() + a.wait
    events, cursor = read(path, a.after)
    # Wait for something worth waking up for: a few seconds of new events, or the end.
    while time.time() < deadline:
        if any(e.get("e") == "end" for e in events):
            break
        if len([e for e in events if e.get("e") == "state"]) >= max(3, int(a.wait * 0.6)):
            break
        time.sleep(1.0)
        events, cursor = read(path, a.after)

    started = os.path.exists(path) and (a.after > 0 or len(events) > 0)
    out = {"cursor": cursor, "started": started, "ended": any(e.get("e") == "end" for e in events),
           "clock": events[-1]["t"] if events else None, "events": [], "frames": []}
    states = [e for e in events if e.get("e") == "state"]
    latest = states[-1]["players"] if states else []
    role = a.role
    me = role[4:] if role.startswith("bot:") else None

    def brief(p):
        return {"n": p["n"], "at": p["p"], "hp": p["hp"], "aid": p["aid"], "held": p["held"], "alive": p["alive"]}

    if me:
        mine = [p for p in latest if p["n"] == me]
        if mine:
            out["you"] = mine[0]
            out["round_left"] = states[-1].get("round_left")
        out["others"] = [brief(p) for p in latest if p["n"] != me]
        # a trail of where the robot has been, every third second, to spot it standing still or going in circles
        out["trail"] = [[s["t"]] + p["p"] for s in states[::3] for p in s["players"] if p["n"] == me][-8:]
    elif latest:
        out["others"] = [brief(p) for p in latest]

    if states:
        out["mode"] = states[-1].get("mode")
        out["level"] = states[-1].get("level")
        out["objective"] = states[-1].get("objective")
    attacks = {}
    for e in events:
        kind = e.get("e")
        if kind in ("state",):
            continue
        if kind == "frame":
            wanted = (role == "all") or (role == "light" and e["role"] in ("light", "view")) or (me and e["role"] == "pov_" + me)
            if wanted:
                out["frames"].append({"file": os.path.abspath(os.path.join(a.session, e["file"])), "t": e["t"],
                                      "cam": e.get("cam"), "note": e.get("note")})
            continue
        if kind == "attack":
            # Too many to list one by one: count them per shooter and weapon.
            key = (e.get("who"), e.get("weapon"))
            attacks[key] = attacks.get(key, 0) + 1
            continue
        if role == "light":
            if kind in ("death", "start", "end", "round"):
                out["events"].append(e)
            continue
        if me:
            involved = me in (e.get("who"), e.get("victim"), e.get("attacker")) or kind in ("start", "end", "round", "objective")
            if not involved:
                continue
        out["events"].append(e)
    for (who, weapon), n in sorted(attacks.items(), key=lambda kv: -kv[1]):
        if role in ("sound", "all") or who == me:
            out["events"].append({"e": "attacks", "who": who, "weapon": weapon, "count": n})
    if len(out["events"]) > 60:
        out["dropped"] = len(out["events"]) - 60
        out["events"] = out["events"][-60:]
    if role == "light":
        # the lighting observer wants both kinds: the roaming ghost and the player's real screen
        out["frames"] = [f for f in out["frames"] if "view_" in f["file"]][-2:] + [f for f in out["frames"] if "light_" in f["file"]][-3:]
    else:
        out["frames"] = out["frames"][-3:]
    json.dump(out, sys.stdout, separators=(",", ":"))
    sys.stdout.write("\n")


if __name__ == "__main__":
    main()
