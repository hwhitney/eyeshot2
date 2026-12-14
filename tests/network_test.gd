extends SceneTree
## Network test. Starts a headless dedicated server, then checks:
##   1. a client on the same version is accepted
##   2. a client on a different version is refused with a reason
##   3. the LAN beacon is heard
## Run:  godot --headless --path . --script res://tests/network_test.gd

const PORT := 24900


func _init() -> void:
	var exe := OS.get_executable_path()
	var base := ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--"]
	var server_pid := OS.create_process(exe, base + ["--server", "--port=%d" % PORT])
	OS.delay_msec(2000)

	var addr := "--join=127.0.0.1:%d" % PORT
	var fails := 0
	fails += _case("same version is accepted", exe, base + [addr, "--expect=accept", "--name=Tester"])
	fails += _case("stale version is refused", exe, base + [addr, "--expect=refuse", "--fake-version=0.0.1-stale"])
	fails += _case("LAN beacon is heard", exe, base + ["--discover"])
	# Two clients in the game at once: each must see the other's movement relayed.
	var buddy := OS.create_process(exe, base + [addr, "--expect=sync", "--name=Buddy"])
	fails += _case("players see each other move", exe, base + [addr, "--expect=sync", "--name=Tester"])
	OS.kill(buddy)
	fails += _case("server snaps back an impossible move", exe, base + [addr, "--expect=cheat", "--cheat-teleport"])

	# Melee is resolved by the server: three frontal stabs kill (9 + 9 + 2 of 20 HP),
	# one from behind kills outright, and the victim comes back after 3 s.
	var dummy := OS.create_process(exe, base + [addr, "--expect=stay", "--name=Dummy", "--at=0.5,0.1,9,0,0"])
	OS.delay_msec(1500)
	fails += _case("three frontal stabs kill, victim respawns", exe, base + [addr, "--expect=melee", "--auto-fire", "--at=0.5,0.1,7.4,180,0"])
	OS.kill(dummy)
	dummy = OS.create_process(exe, base + [addr, "--expect=stay", "--name=Dummy", "--at=0.5,0.1,9,0,0"])
	OS.delay_msec(1500)
	fails += _case("one backstab kills", exe, base + [addr, "--expect=backstab", "--auto-fire", "--at=0.5,0.1,10.6,0,0"])
	OS.kill(dummy)

	# Guns: walk onto the Opia-gun pickup, then shoot a target 5 m away. From behind
	# the eye is just a body part (4 damage, five hits); from the front, aimed at
	# the pupil, eye-shots do double.
	dummy = OS.create_process(exe, base + [addr, "--expect=stay", "--name=Dummy", "--at=4,0.1,5,0,0"])
	OS.delay_msec(1500)
	fails += _case("five body hits kill with the Opia-gun", exe, base + [addr, "--expect=gun", "--auto-fire", "--at=4,0.1,10,0,-1.5"])
	OS.kill(dummy)
	OS.delay_msec(21000)   # the gun pickup comes back after 20 s
	dummy = OS.create_process(exe, base + [addr, "--expect=stay", "--name=Dummy", "--at=4,0.1,5,180,0"])
	OS.delay_msec(1500)
	fails += _case("eye-shots do double damage", exe, base + [addr, "--expect=eyeshot", "--auto-fire", "--at=4,0.1,10,0.9,-0.72"])
	OS.kill(dummy)
	# The air-puff gun is a cone: aimed 8 degrees wide of a target 5 m away it still lands.
	dummy = OS.create_process(exe, base + [addr, "--expect=stay", "--name=Dummy", "--at=-17,0.1,0,0,0"])
	OS.delay_msec(1500)
	fails += _case("five off-centre air puffs kill", exe, base + [addr, "--expect=puff", "--auto-fire", "--at=-17,0.1,5,8,-1.5"])
	OS.kill(dummy)
	# The cannon: two rockets on a target 8 m away kill (10 each at the centre), a reload
	# between them, and the shooter is outside the 6 m blast.
	dummy = OS.create_process(exe, base + [addr, "--expect=stay", "--name=Dummy", "--at=6,0.1,2,0,0"])
	OS.delay_msec(1500)
	fails += _case("two rockets kill, shooter unharmed", exe, base + [addr, "--expect=rocket", "--auto-fire", "--at=6,0.1,-6,180,-1.5"])
	OS.kill(dummy)
	# The rifle: scoped, two body hits from behind kill a target 6 m away on the deck.
	dummy = OS.create_process(exe, base + [addr, "--expect=stay", "--name=Dummy", "--at=16,3.1,-13,-90,0"])
	OS.delay_msec(1500)
	fails += _case("two scoped rifle hits kill", exe, base + [addr, "--expect=rifle", "--auto-fire", "--auto-scope", "--no-sway", "--at=10,3.1,-13,-90,-4"])
	OS.kill(dummy)
	# Right mouse on the Opia-gun: three triple doses (7 each) kill a target from behind.
	dummy = OS.create_process(exe, base + [addr, "--expect=stay", "--name=Dummy", "--at=17,3.1,-12,0,0"])
	OS.delay_msec(1500)
	fails += _case("three triple doses kill", exe, base + [addr, "--expect=overdose", "--auto-alt", "--at=17,3.1,-7,0,-1.5"])
	OS.kill(dummy)
	# Right mouse on the air-puff gun: nobody is hurt, the target is thrown back.
	dummy = OS.create_process(exe, base + [addr, "--expect=stay", "--name=Dummy", "--at=-5,0.1,5.5,0,0"])
	OS.delay_msec(1500)
	fails += _case("an air blast throws the target without hurting it", exe, base + [addr, "--expect=airblast", "--auto-alt", "--at=-5,0.1,9.5,0,-1.5"])
	OS.kill(dummy)
	# The Astigmatism crossbow: a line of five bolts at 3 damage each; aimed low so the recoil climbs up the body.
	dummy = OS.create_process(exe, base + [addr, "--expect=stay", "--name=Dummy", "--at=-1,0.1,13.5,-90,0"])
	OS.delay_msec(1500)
	fails += _case("the Astigmatism crossbow's line of bolts kills", exe, base + [addr, "--expect=bolts", "--auto-fire", "--at=-10,0.1,13.5,-90,-5"])
	OS.kill(dummy)
	# The gatling must spin for a second before its first round, then 7 x 3 damage kills.
	dummy = OS.create_process(exe, base + [addr, "--expect=stay", "--name=Dummy", "--at=-3,0.1,6,180,0"])
	OS.delay_msec(1500)
	fails += _case("gatling spins up, then seven hits kill", exe, base + [addr, "--expect=gatling", "--auto-fire", "--at=-3,0.1,1,180,-1.5"])
	OS.kill(dummy)
	OS.kill(server_pid)

	# Vision aids are server-run pickups. Contacts on a short wear time must kill.
	var aid_server := OS.create_process(exe, base + ["--server", "--port=%d" % (PORT + 2), "--contacts-wear=1.5", "--surgery-scale=0.2", "--scan-ms=250", "--hdmi-fault=0", "--pink-after=2", "--pink-damage=0"])
	OS.delay_msec(2000)
	var aid_addr := "--join=127.0.0.1:%d" % (PORT + 2)
	fails += _case("reading all four lines of four letters, then the eye scan, grants armor", exe, base + [aid_addr, "--expect=exam-pass", "--auto-exam=right", "--at=-9,0.1,-12,0,0"])
	fails += _case("a misread line fails the exam", exe, base + [aid_addr, "--expect=exam-fail", "--auto-exam=wrong", "--at=-9,0.1,-12,0,0"])
	fails += _case("standing on the PRK pad gives surgery for 10 HP", exe, base + [aid_addr, "--expect=prk", "--at=-17.2,0.1,-12.6,0,0"])
	fails += _case("conjunctivitis sets in on a long life", exe, base + [aid_addr, "--expect=pink", "--at=0,0.1,0,0,0"])
	fails += _case("walking onto glasses fits them", exe, base + [aid_addr, "--expect=glasses", "--at=-12,0.1,2,0,0"])
	fails += _case("over-worn contacts cause fatal hypoxia", exe, base + [aid_addr, "--expect=hypoxia", "--at=8,0.1,10,0,0"])
	OS.kill(aid_server)
	# Teams: whoever joins goes to the smaller side, VIOLET first. With one VIOLET
	# player standing there, the next to join is ORANGE and can hurt them; with one
	# on each side, the next is VIOLET again and cannot.
	var team_server := OS.create_process(exe, base + ["--server", "--teams", "--port=%d" % (PORT + 5)])
	OS.delay_msec(2000)
	var team_addr := "--join=127.0.0.1:%d" % (PORT + 5)
	dummy = OS.create_process(exe, base + [team_addr, "--expect=stay", "--name=Dummy", "--at=0.5,0.1,9,0,0"])
	OS.delay_msec(1500)
	fails += _case("the other team can be stabbed", exe, base + [team_addr, "--expect=backstab", "--auto-fire", "--at=0.5,0.1,10.6,0,0"])
	OS.kill(dummy)
	OS.delay_msec(500)
	OS.kill(team_server)
	team_server = OS.create_process(exe, base + ["--server", "--teams", "--port=%d" % (PORT + 6)])
	OS.delay_msec(2000)
	team_addr = "--join=127.0.0.1:%d" % (PORT + 6)
	dummy = OS.create_process(exe, base + [team_addr, "--expect=stay", "--name=Dummy", "--at=0.5,0.1,9,0,0"])
	OS.delay_msec(1500)
	var other := OS.create_process(exe, base + [team_addr, "--expect=stay", "--name=Other", "--at=-9,0.1,-12,0,0"])
	OS.delay_msec(1500)
	fails += _case("a team-mate cannot", exe, base + [team_addr, "--expect=friendly", "--auto-fire", "--at=0.5,0.1,10.6,0,0"])
	OS.kill(other)
	OS.kill(dummy)
	OS.kill(team_server)
	fails += _case("bots play a full round and the next one starts", exe, base + ["--solo", "--port=%d" % (PORT + 3), "--bots=3", "--round-seconds=25", "--probe=round"])
	fails += _case("bots can see and kill the hosting player", exe, base + ["--solo", "--port=%d" % (PORT + 4), "--bots=4", "--bot-tier=hard", "--probe=hunted", "--at=0,0.1,0,0,0"])
	# Second tricks added with the newer guns: the Desiccator's dash and the Detacher's mine.
	fails += _case("the Desiccator's dash throws its owner forward", exe, base + ["--solo", "--port=%d" % (PORT + 7), "--probe=dash", "--hold=desiccator", "--auto-alt", "--at=0,0.1,0,0,0"])
	fails += _case("a robot that walks up to a mine sets it off", exe, base + ["--solo", "--port=%d" % (PORT + 8), "--bots=2", "--bot-tier=hard", "--probe=mine", "--hold=detacher", "--auto-alt", "--at=0,0.1,0,0,-30"])
	fails += _case("E swaps the eyewear worn for a pair on the floor", exe, base + ["--solo", "--port=%d" % (PORT + 31), "--probe=eyeswap", "--bots=0", "--level=warehouse", "--at=0,0.1,-10,0,0"])
	var obj_port := PORT + 40
	for obj_mode: Array in [["ctf", "LENS HEIST: a robot lifts a lens"], ["hill", "FOCAL POINT: a side holds the point"], ["payload", "KIOSK RUN: the kiosk rolls"],
			["stations", "CHART WAR: a chart is scored on"], ["specs", "ONE GOOD PAIR: a robot wears the glasses"]]:
		fails += _case(obj_mode[1], exe, base + ["--solo", "--port=%d" % obj_port, "--mode=%s" % obj_mode[0], "--bots=6", "--bot-tier=medium", "--level=warehouse", "--probe=objective"])
		obj_port += 1
	fails += _case("THE DELIVERY: robots take the kiosk from packing bench to optician", exe, base + ["--solo", "--port=%d" % (PORT + 46), "--mode=payload", "--bots=5", "--bot-tier=medium", "--level=delivery", "--probe=delivery", "--walkover", "--probe-seconds=300"])
	# The kiosk's blue screen: open it, reseat the HDMI lead, then it tests as usual.
	var fault_server := OS.create_process(exe, base + ["--server", "--port=%d" % (PORT + 48), "--hdmi-fault=1", "--hdmi-fix-ms=500", "--scan-ms=250"])
	OS.delay_msec(2500)
	fails += _case("a kiosk with no signal is opened, its HDMI lead reseated, then the test passes", exe, base + ["--join=127.0.0.1:%d" % (PORT + 48), "--expect=exam-pass", "--auto-exam=right", "--at=-9,0.1,-12,0,0"])
	OS.kill(fault_server)
	var slow_server := OS.create_process(exe, base + ["--server", "--port=%d" % (PORT + 49), "--hdmi-fault=0", "--net-fault=1", "--scan-ms=250"])
	OS.delay_msec(2500)
	fails += _case("a kiosk with slow internet: both antennas tilted and locked, low data mode, then the test passes", exe, base + ["--join=127.0.0.1:%d" % (PORT + 49), "--expect=exam-pass", "--auto-exam=right", "--at=-9,0.1,-12,0,0"])
	OS.kill(slow_server)
	fails += _case("a person drives the truck from the cab", exe, base + ["--solo", "--port=%d" % (PORT + 47), "--mode=payload", "--bots=0", "--level=delivery", "--payload-stage=2,10", "--probe=drive"])
	# The lobby, and people coming and going.
	var play := ["--mode=payload", "--level=delivery", "--bots=4"]
	fails += _case("the lobby: nobody plays until the host starts; robots even the sides", exe, base + ["--solo", "--port=%d" % (PORT + 50), "--lobby", "--probe=lobby"] + play)
	var lobby_host := OS.create_process(exe, base + ["--solo", "--port=%d" % (PORT + 51), "--lobby", "--lobby-start=9"] + play)
	OS.delay_msec(4000)
	fails += _case("a joiner sees the lobby, changes sides, and starts the round on that side", exe, base + ["--join=127.0.0.1:%d" % (PORT + 51), "--expect=lobby", "--name=Joiner"])
	OS.kill(lobby_host)
	OS.create_process(exe, base + ["--solo", "--port=%d" % (PORT + 52), "--die-after=14"] + play)
	OS.delay_msec(4000)
	fails += _case("when the host vanishes a joined player is told and goes back to the menu", exe, base + ["--join=127.0.0.1:%d" % (PORT + 52), "--expect=hostgone", "--name=Stayer"])
	var subs_host := OS.create_process(exe, base + ["--solo", "--port=%d" % (PORT + 53), "--probe=subs"] + play)
	OS.delay_msec(8000)
	var leaver := OS.create_process(exe, base + ["--join=127.0.0.1:%d" % (PORT + 53), "--expect=stay", "--stay-seconds=30", "--name=Leaver"])
	OS.delay_msec(10000)
	OS.kill(leaver)
	OS.delay_msec(6000)
	leaver = OS.create_process(exe, base + ["--join=127.0.0.1:%d" % (PORT + 53), "--expect=stay", "--stay-seconds=30", "--name=Leaver"])
	var waited := 0
	while OS.is_process_running(subs_host) and waited < 30000:
		OS.delay_msec(250)
		waited += 250
	var subs_ok := not OS.is_process_running(subs_host) and OS.get_process_exit_code(subs_host) == 0
	OS.kill(leaver)
	if OS.is_process_running(subs_host):
		OS.kill(subs_host)
	print("%s  a robot stands in for someone who leaves, on their side, and steps out when they come back" % ("PASS" if subs_ok else "FAIL"))
	fails += 0 if subs_ok else 1
	# The Nystagmatic's bank shot: aimed at the floor half way to a robot standing 8 m off, the round skips up into it.
	dummy = OS.create_process(exe, base + ["--join=127.0.0.1:%d" % (PORT + 10), "--expect=stay", "--name=Dummy", "--at=6,0.1,2,0,0"])
	fails += _case("a bank shot skips off the floor into a robot", exe, base + ["--solo", "--port=%d" % (PORT + 10), "--probe=bank", "--hold=nystag", "--auto-alt", "--at=6,0.1,-6,180,-24.6"])
	OS.kill(dummy)
	# Level rotation: when the round ends the whole session moves to the next level, robots and joined players with it.
	var rot_server := OS.create_process(exe, base + ["--server", "--rotate", "--level=warehouse", "--bots=3", "--round-seconds=12", "--port=%d" % (PORT + 9)])
	OS.delay_msec(2500)
	fails += _case("a joined player is carried to the next level", exe, base + ["--join=127.0.0.1:%d" % (PORT + 9), "--expect=rotate", "--name=Tester"])
	OS.kill(rot_server)
	# OUTBREAK: one robot is given pink eye and it spreads; a joined player's roster follows the sides as they change.
	var out_server := OS.create_process(exe, base + ["--server", "--mode=outbreak", "--level=warehouse", "--bots=6", "--round-seconds=300", "--port=%d" % (PORT + 11)])
	OS.delay_msec(2500)
	fails += _case("pink eye spreads in an outbreak", exe, base + ["--join=127.0.0.1:%d" % (PORT + 11), "--expect=outbreak", "--name=Tester"])
	OS.kill(out_server)
	fails += _case("movement feel numbers", exe, base + ["--solo", "--port=%d" % (PORT + 1), "--probe=move"])
	print("\nRESULT: %s" % ("ALL PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(fails)


func _case(title: String, exe: String, args: Array) -> int:
	var out: Array = []
	var code := OS.execute(exe, args, out, true)
	var ok := code == 0
	print("%s  %s" % ["PASS" if ok else "FAIL", title])
	for chunk: String in out:
		for line in chunk.split("\n"):
			if line.begins_with("AUTOTEST"):
				print("      %s" % line.strip_edges())
	return 0 if ok else 1
