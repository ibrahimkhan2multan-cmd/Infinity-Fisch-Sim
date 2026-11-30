class_name PanelFerry
extends PanelBase
## Ferry map: travel between the village and the islands. Travel itself is done
## by the game session (fade + teleport); this panel only validates and asks.

signal travel_requested(dest_id: String)
signal navigate_requested(dest_id: String)

var destinations: Dictionary = {}


func _init() -> void:
	super()
	title = "Ferry"


func _populate(_t: int) -> void:
	content.add_child(UI.label("Money: " + Util.money(Game.money), UI.FONT, UI.C_GOLD))
	var nav_id := str(Game.flags.get("nav", ""))
	if Game.owns_boat():
		var at := str(Game.flags.get("boat_at", "home"))
		var at_name: String = str(destinations.get(at, {}).get("name", at))
		add_row("Your boat", "Sailing is free. Parked at %s. Islands still need their fishing permit to dock." % at_name, [], UI.C_GOOD)
		if nav_id != "":
			add_row("Course set: " + str(destinations.get(nav_id, {}).get("name", nav_id)), "A golden line and light pillar show the way.",
				[["Clear", func():
					Game.flags["nav"] = ""
					Game.items_changed.emit(), true, UI.C_BAD]])
	else:
		add_row("Buy a boat", "%s - sail to any island for free, forever. Permits are still required." % Util.money(Game.BOAT_PRICE),
			[["Buy", func(): Game.buy_boat(), Game.money >= Game.BOAT_PRICE, UI.C_GOLD]])
	if Game.owns_boat():
		add_note("Navigate draws a golden line to the island. Walk to your boat at the dock, board it, and sail along the line. Instant is the free ferry ride.")
	else:
		add_note("Pick a destination. Islands need their fishing permit (buy it at the Fishing Guild) before the captain will sail.")
	for id in destinations:
		var d: Dictionary = destinations[id]
		var permit: String = d.get("permit", "")
		var fare := Game.ferry_fare(int(d.get("fare", 0)))
		var loc: DataTypes.Location = Data.locations.get(permit)
		var has := permit == "" or Game.has_permit(permit)
		var sub := "Fare %s" % (Util.money(fare) if fare > 0 else "free")
		if not has and loc != null:
			sub += " · needs the %s permit (%s, level %d)" % [loc.name, Util.money(loc.cost), loc.level_req]
		var can := has and Game.money >= fare
		var buttons: Array = []
		if Game.owns_boat():
			buttons.append(["Navigate", func():
				Game.flags["nav"] = id
				Game.items_changed.emit()
				close_panel()
				navigate_requested.emit(id), true, UI.C_GOLD])
			buttons.append(["Instant", func():
				close_panel()
				travel_requested.emit(id), can, UI.C_GOOD])
		else:
			buttons.append(["Sail", func():
				close_panel()
				travel_requested.emit(id), can, UI.C_GOOD])
		add_row(String(d["name"]), sub, buttons, UI.C_TEXT if has else UI.C_DIM)
