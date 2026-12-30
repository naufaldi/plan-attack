extends RefCounted

const Sheets = preload("res://campaign_art.gd")
const INK := Color("040612")
const STEEL := [Color("9e9fc7"), Color("50497d"), Color("251e47")]
const LIGHT := Color("fff7cc")
const ICE := Color("63fbe3")
const REGIONS := {
	&"eclipse": Rect2(0, 0, 360, 310),
	&"bridge": Rect2(0, 568, 270, 112),
	&"socket": Rect2(440, 568, 48, 48),
	&"foe_stabilizer": Rect2(324, 568, 58, 58),
	&"foe_anchor": Rect2(382, 568, 58, 58),
	&"foe_auger": Rect2(0, 680, 34, 40),
	&"foe_well": Rect2(0, 310, 258, 258),
	&"escort": Rect2(270, 568, 54, 66),
	&"shard": Rect2(258, 310, 62, 156),
}
