extends RefCounted
## Command-line parsing: `--flag` and `--key=value`, read from both the engine
## args and the user args after `--`, so it works in the editor and in exports.

static func parse() -> Dictionary:
	var out := {}
	for raw: String in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if not raw.begins_with("--"):
			continue
		var body := raw.substr(2)
		var eq := body.find("=")
		if eq == -1:
			out[body] = "true"
		else:
			out[body.substr(0, eq)] = body.substr(eq + 1)
	return out
