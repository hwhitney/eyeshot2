extends RefCounted
## Where a Strabismus Cannon rocket is after flying `d` metres. The barrel is
## off-axis, so the rocket leaves to the shooter's right, bows out about 0.85 m
## by 3 to 4 m, and has swung back onto the line of aim by about 12 m. Close
## shots need a lead to the left. The server and every client use this one
## function, so what you see is where it is.

const START := 0.8          ## metres ahead of the eye where the flight begins


static func at(origin: Vector3, aim: Vector3, d: float) -> Vector3:
	var side := aim.cross(Vector3.UP)
	if side.length_squared() < 0.001:
		side = Vector3.RIGHT
	side = side.normalized()
	var bow := (0.30 + 0.30 * d) * exp(-pow(d / 5.0, 2.0))
	var drop := 0.14 * exp(-d / 3.0)
	return origin + aim * d + side * bow - side.cross(aim) * drop
