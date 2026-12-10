"""Balance figures from recorded matches (see src/dev/playtest.gd).

    python tools/balance_report.py SESSION_DIR [SESSION_DIR ...]

Prints, over all the sessions together: how each weapon did (shots, hits,
kills, damage per second of fighting), how long lives and fights last, how
long players go without a vision aid, where people die, and robots that stood
still for a long time (a sign of a stuck path or an order they cannot finish).
"""
import collections
import json
import os
import sys


def load(d):
    p = os.path.join(d, "events.jsonl")
    out = []
    if os.path.exists(p):
        for line in open(p, encoding="utf-8"):
            try:
                out.append(json.loads(line))
            except ValueError:
                pass
    return out


def main():
    shots = collections.Counter(); hits = collections.Counter(); dmg = collections.Counter()
    kills = collections.Counter(); tags = collections.Counter(); ranges = collections.defaultdict(list)
    lives = []; aid_wait = []; aids = collections.Counter(); pickups = collections.Counter()
    fights = []; zones = collections.Counter(); still = []; errors = 0; seconds = 0.0; deaths = 0
    exams = collections.Counter()
    for d in sys.argv[1:]:
        ev = load(d)
        if not ev:
            continue
        seconds += ev[-1].get("t", 0.0)
        err = os.path.join(d, "errors.txt")
        if os.path.exists(err) and os.path.getsize(err) > 0:
            errors += 1
        first_hit = {}
        last_pos = {}
        for e in ev:
            k = e.get("e")
            if k == "attack":
                shots[e["weapon"]] += 1
            elif k == "hit":
                w = e["weapon"]; hits[w] += 1; dmg[w] += e["amount"]; ranges[w].append(e.get("range", 0.0))
                if e.get("tag"):
                    tags[(w, e["tag"])] += 1
                first_hit.setdefault(e["victim"], e["t"])
            elif k == "death":
                deaths += 1
                kills[e.get("weapon")] += 1; lives.append(e.get("lived_s", 0.0))
                if e["victim"] in first_hit:
                    fights.append(e["t"] - first_hit.pop(e["victim"]))
                p = e.get("pos", [0, 0, 0])
                zones[("deck" if p[1] > 2.5 else "floor", "W" if p[0] < -12 else ("E" if p[0] > 12 else "mid"), "N" if p[2] < -10 else ("S" if p[2] > 10 else "mid"))] += 1
            elif k == "respawn":
                first_hit.pop(e.get("who"), None)
            elif k == "aid":
                aids[(e["kind"] or "none", e["reason"])] += 1
                if e["reason"] == "fitted":
                    aid_wait.append(e.get("since_spawn_s", 0.0))
            elif k == "pickup":
                pickups[e["kind"]] += 1
            elif k == "exam":
                exams[e["outcome"]] += 1
            elif k == "state":
                for p in e["players"]:
                    key = (d, p["n"])
                    prev = last_pos.get(key)
                    if p["alive"] and prev and abs(prev[0][0] - p["p"][0]) + abs(prev[0][2] - p["p"][2]) < 0.3:
                        last_pos[key] = (prev[0], prev[1], e["t"])
                    else:
                        if prev and prev[2] - prev[1] > 20:
                            still.append((round(prev[2] - prev[1]), p["n"], [round(x) for x in prev[0]], os.path.basename(d)))
                        last_pos[key] = (p["p"], e["t"], e["t"])
        for key, prev in last_pos.items():
            if prev[2] - prev[1] > 20:
                still.append((round(prev[2] - prev[1]), key[1], [round(x) for x in prev[0]], os.path.basename(d)))

    def med(v):
        v = sorted(v)
        return v[len(v) // 2] if v else 0.0

    print("sessions %d   match time %.0f s   deaths %d   runs with script errors %d" % (len(sys.argv) - 1, seconds, deaths, errors))
    print("\nWEAPON          shots  hits  hit%%  dmg   kills  kill%%  median range")
    total_k = max(1, sum(kills.values()))
    for w in sorted(set(shots) | set(kills), key=lambda w: -kills[w]):
        if w is None:
            continue
        print("%-14s %6d %5d %5.0f %5d %6d %5.0f%%  %5.1f m" % (w, shots[w], hits[w], 100.0 * hits[w] / max(1, shots[w]), dmg[w], kills[w], 100.0 * kills[w] / total_k, med(ranges[w])))
    print("tags:", dict(tags))
    print("\nlife length: median %.1f s, shortest tenth under %.1f s" % (med(lives), sorted(lives)[len(lives) // 10] if lives else 0))
    print("fight length (first hit to death): median %.1f s" % med(fights))
    print("seconds from spawn to an aid: median %.1f, slowest tenth over %.1f" % (med(aid_wait), sorted(aid_wait)[-max(1, len(aid_wait) // 10)] if aid_wait else 0))
    print("aids:", dict(aids))
    print("pickups taken:", dict(pickups))
    print("exams:", dict(exams))
    print("deaths by zone:", zones.most_common(8))
    still.sort(reverse=True)
    print("stood still over 20 s (seconds, who, where, run):", still[:10])


if __name__ == "__main__":
    main()
