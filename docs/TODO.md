# Eye-Shot 2.0 to-do

Things to fix, newest notes first. Tick an item off or delete it when it's done.

## From the office play test, 14 Dec 2026 (Build 60)

- [ ] **Frame rate was awful for everyone except Henry.** Could be a Mac thing, could be a
      host vs non-host thing. To tell them apart: have a Mac host with a Windows PC joining,
      and compare a Windows joiner against a Mac joiner in the same game.
- [ ] **Some actions along the way should be locked in as checkpoints, or at least be harder
      to undo.**

## Found while setting up the office PC, 14 Dec 2026

- [ ] **Network test "the other team can be stabbed" fails on Build 58's code.** The attacker
      joins, sees the other player (roster=2) and times out after 10 s without a kill; it
      fails every time, also when run on its own. Cause not found. Build 60 was exported
      with `-SkipTests` because of it.
- [ ] **`docs/BUILDS.md` has no row for Build 60.** There was no Build 59 export: the counter
      was already at 59 on the office PC before the run that made 60.
