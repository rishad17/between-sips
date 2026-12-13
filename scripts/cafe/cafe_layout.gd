class_name CafeLayout
extends RefCounted
## Shared positions for the café scene (1920x1080 reference resolution).
## Keeping them in one place means the outside view, rain and window frames
## always line up, and painted art can be made to the same measurements.

const SCREEN := Vector2(1920, 1080)

## The window opening: everything outside is drawn inside this rectangle.
const WINDOW_RECT := Rect2(830, 90, 1060, 670)
const WINDOW_FRAME := 20.0
## Vertical bars (mullions) between the three window panes: x start and width.
const MULLIONS := [Vector2(1181, 18), Vector2(1521, 18)]
## Horizontal bar separating the small top panes from the main panes: y start and height.
const TRANSOM := Vector2(242, 16)

const CEILING_HEIGHT := 58.0
const SILL_Y := 760.0
const FLOOR_Y := 836.0  ## Where the wall meets the floor (the floor is deep: two rows of tables).
const COUNTER_TOP_Y := 772.0
const COUNTER_FRONT_Y := 802.0
const COUNTER_RIGHT := 930.0  ## Suzanne's counter (made shorter so the floor feels bigger).

## Pendant lamp bulb positions (the glow is centred here).
const PENDANT_LAMPS := [Vector2(560, 214), Vector2(1060, 236), Vector2(1420, 196), Vector2(1765, 244)]

## Two-person tables: centre of the table top, its radii at depth 1, and depth
## (1.0 = front row; smaller = farther back, drawn smaller). Guests sit on
## each side in profile, facing each other. They use the whole floor in front
## of the window (the HUD's action buttons sit on the counter front instead).
## Full-size tables (as originally); the shorter counter leaves room to space them out.
const TABLES := [
	{"id": "back_left", "center": Vector2(1300, 792), "radii": Vector2(74, 14), "depth": 0.8},
	{"id": "back_right", "center": Vector2(1700, 792), "radii": Vector2(74, 14), "depth": 0.8},
	{"id": "front_left", "center": Vector2(1112, 901), "radii": Vector2(74, 14), "depth": 1.0},
	{"id": "front_right", "center": Vector2(1500, 901), "radii": Vector2(74, 14), "depth": 1.0},
]
## Seat geometry at depth 1: hips this far from the table centre, this far
## below the table top, and the feet this far below the hips.
const SEAT_OFFSET := 88.0
const SEAT_BELOW_TOP := 60.0
const SEAT_LEG_DROP := 101.0

## Customers walk in along this line (feet y), in front of the tables, and
## enter/leave through the door. Walking guests are drawn at WALK_SCALE.
const WALK_Y := 1068.0
const DOOR := Vector2(2000, 1068)
const WALK_SCALE := 0.92

## Places where customers can sit (two per table, built from TABLES).
## pos = the guest's hips; "floor_y" = where their feet rest; "facing" = 1 looks
## right, -1 looks left (side view); "depth" scales the guest; "table" = table id.
static var _seats: Array = []


static func get_seats() -> Array:
	if _seats.is_empty():
		for table in TABLES:
			var d: float = table.depth
			var top: Vector2 = table.center
			for facing in [1, -1]:
				var pos := Vector2(top.x - facing * SEAT_OFFSET * d, top.y + SEAT_BELOW_TOP * d)
				_seats.append({
					"id": "%s_%s" % [table.id, "l" if facing == 1 else "r"],
					"pos": pos,
					"floor_y": pos.y + SEAT_LEG_DROP * d,
					"layer": "front",
					"table": table.id,
					"facing": facing,
					"depth": d,
				})
	return _seats


# --- Decoration placement (Milestone 5) ------------------------------------
## Where each kind of decoration may stand. Positions are the item's
## bottom-centre. "counter" and "sill" items snap to a fixed height.
const DECOR_FLOOR_AREA := Rect2(960, 850, 950, 225)   ## Floor in front of the window.
const DECOR_WALL_AREA := Rect2(20, 150, 800, 610)      ## Left wall, brick and panels (bottom edges).
const DECOR_COUNTER_SPAN := Vector2(30, 910)           ## x range on the counter top.
const DECOR_SILL_SPAN := Vector2(850, 1870)            ## x range on the window sill.
const DECOR_GRID := 20.0

