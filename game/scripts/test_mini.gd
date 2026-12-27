extends Node
## The small map beside every bigger building: tools/hidden_test.sh mini
func run(check: Node) -> void:
	var map: ArenaMap = check.main.map
	var p: Player = check.main.player
	var s := Sheets.new()
	s.check = check
	add_child(s)
	var seen := {}
	for site in map.sites:
		if seen.has(site[2]) or s.n > 8:
			continue
		seen[site[2]] = true
		p.global_position = map.doors[0].outside if site[2] == "truck" else map.base_of(site) * Vector3(2.0 if site[2] != "boat" else 7.0, 0.5, site[4] + 4.0)
		p.pivot.rotation = Vector3(-0.05, site[3] + 0.15, 0)
		p.facing = p.pivot.rotation.y + PI
		await check.ticks(30)
		await s.paste()
	s.save("mini")
