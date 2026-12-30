extends SceneTree
## Hält die rechte Hand jedes Werkzeug richtig herum? Der Daumen darf nicht nach unten oder außen zeigen, der Handrücken nicht nach innen.
## Eigene Ansicht und Figur, in Ruhe und bei der Arbeit an Boden, Wand und Decke: godot --headless --path . -s tests/grip.gd

var bad := 0


func _init() -> void:
	var arm := Arm.new()
	var robot := Robot.new()
	var from := Worker.SHOULDER
	for tool in 3:
		for tier in 5:
			var size := Transform3D()
			_look(arm, tool, tier, "Ruhe", ToolPose.rest(tool, tier), from)
			var hold := robot._hold(tool, tier)
			_look(arm, tool, tier, "Figur", Transform3D(hold, Vector3(0.05, -0.34, -0.24) - hold * ToolModels.grip(tool, tier)[0]), Vector3.ZERO)
			for n: Vector3 in [Vector3.BACK, Vector3.UP, Vector3.DOWN]:
				var at := Vector3(0.05, 0.3, -1.1) if n == Vector3.DOWN else Vector3(0.05, -0.9, -0.9) if n == Vector3.UP else Vector3(0.05, -0.1, -1.1)
				match tool:
					Plan.HAMMER: size = ToolPose.hammer(tier, at, n, Vector3.ZERO, Vector3.RIGHT, 0.0, 1.2)
					Plan.SAW: size = ToolPose.saw(tier, at, n, Vector3.UP if n == Vector3.BACK else Vector3.FORWARD, Vector3.ZERO, 0.0, 1.2)
					Plan.SCREW: size = ToolPose.screw(tier, at, n, Vector3.ZERO, Vector3.RIGHT, ToolPose.REGRIP * 0.25, 1.2)
				if tool != Plan.SAW or n != Vector3.DOWN:        # von unten wird nicht gesägt
					_look(arm, tool, tier, "Wand" if n == Vector3.BACK else "Boden" if n == Vector3.UP else "Decke", size, from)
	arm.free()
	robot.free()
	print("grip: %d FEHLER" % bad if bad else "grip: OK")
	quit(1 if bad else 0)


func _look(arm: Arm, tool: int, tier: int, what: String, x: Transform3D, from: Vector3) -> void:
	arm.pose(from, x * ToolModels.grip(tool, tier)[0], ToolPose.axis(tool, tier, x.basis), Vector3(0.7, -1.0, 0.1))
	var b := arm._hand.transform.basis.orthonormalized()
	var thumb := b.y
	var back := b.x                  # der Handrücken an den Knöcheln
	var wrong := thumb.y < -0.45 and back.x < 0.45 or thumb.x > 0.6 or back.x < -0.45 and back.y < 0.45
	bad += int(wrong)
	if wrong or "all" in OS.get_cmdline_user_args():
		print("%s %-15s %-5s Daumen %s Handrücken %s Handgelenk %s" % ["FALSCH" if wrong else "gut   ", ToolModels.FILES[tool * 10 + tier], what, thumb.snappedf(0.1), back.snappedf(0.1), b.z.snappedf(0.1)])
