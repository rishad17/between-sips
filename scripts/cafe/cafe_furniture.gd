extends PlaceholderLayer
## Back furniture layer (placeholder art), drawn behind every guest.
##
## Since the café was reworked into two rows of two-person tables, the window
## bench is gone: this layer only adds the soft shadow where the wainscot meets
## the floor. The tables and chairs are drawn by CafeTables (cafe_tables.gd) in
## the y-sorted FloorCustomers layer. Hazel, the café cat, sleeps on the window
## sill as a child node of this layer (cafe_cat.gd).

## Kept so older scenes that set "part" still load. Only "Back" is used.
@export_enum("All", "Back") var part := 1


func _draw_placeholder() -> void:
	# Contact shadow along the bottom of the wall, and a thin skirting board.
	var y := CafeLayout.FLOOR_Y
	DrawKit.vgrad_rect(self, Rect2(832, y, 1088, 26), Color(0, 0, 0, 0.32), Color(0, 0, 0, 0))
	draw_rect(Rect2(832, y - 8, 1088, 8), Color("3a2418"))
	draw_rect(Rect2(832, y - 8, 1088, 2), Color(1, 0.85, 0.65, 0.12))
