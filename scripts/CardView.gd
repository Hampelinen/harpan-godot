extends Control
class_name CardView

enum ViewType {TABLEAU, STOCK, WASTE, FOUNDATION}

var view_type: ViewType = ViewType.TABLEAU

signal clicked(card: Card)

@onready var border: ColorRect = $InnerFrame/Border
@onready var fill: ColorRect = $InnerFrame/Fill
@onready var label: Label = $cardTxt
@onready var bottomTxt: Label = $cardTxtBottom
@onready var centerTxt: Label = $cardTxtCenter

var card: Card

func _ready() -> void:
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 0.0
	anchor_bottom = 0.0
	
	size = Vector2(96,128)
	
	#print("CardView ready, rect:", get_global_rect())

func set_card(c: Card) -> void:
	card = c
	refresh_from_card()

func refresh_from_card() -> void:
	if card == null:
		#Same as background color
		fill.color = Color("#2F6F3E")
		label.text = ""
		bottomTxt.text = ""
		centerTxt.text = ""
		return
	else:
		var rank_name: String = _replace_card_rank(card.rank)
		var suit_symbol: String = _replace_suit_with_symbol(card.suit)
		label.text = rank_name
		bottomTxt.text = rank_name
		#label.text = " %s\n %s" % [rank_name, suit_symbol]
		#bottomTxt.text = " %s\n %s" % [rank_name, suit_symbol]
		centerTxt.text = suit_symbol
	_update_color()

func _update_color():
	if not card.face_up:
		fill.color = Color("#3355AA")
		label.text = ""
		bottomTxt.text = ""
		centerTxt.text = ""
		return
	fill.color = Color("#E6E6E6")
	if card.color == "red":
		label.modulate = Color("#AA3333")
		bottomTxt.modulate = Color("#AA3333")
		centerTxt.modulate = Color("#AA3333")
		#fill.color = Color("#AA3333")
	else:
		label.modulate = Color("#333333")
		bottomTxt.modulate = Color("#333333")
		centerTxt.modulate = Color("#333333")
		#fill.color = Color("#333333")
		

func _replace_card_rank(rank: int) -> String:
	match rank:
		1: 
			return "A"
		11: 
			return "J"
		12: 
			return "Q"
		13: 
			return "K"
		_:
			return str(rank)

func _replace_suit_with_symbol(suit: String) -> String:
	match suit:
		"D":
			return "♦"
		"H":
			return "♥"
		"S":
			return "♠"
		"C":
			return "♣"
		_:
			return ""

func set_highlight(active:bool) -> void:
	if active:
		border.color = Color("#FFD966")
		border.modulate = Color(1.0,1.0,0.7)
		border.size_flags_horizontal = Control.SIZE_FILL
	else:
		border.color = Color("#333333")
		border.modulate = Color(1,1,1)

func _gui_input(event: InputEvent) -> void:
	pass
	#if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
	#	print("CLICK on CardView, type:", view_type, " card:", card)
		
	#	if view_type == ViewType.STOCK:
	#		Game.draw_from_stock()
