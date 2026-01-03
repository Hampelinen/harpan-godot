extends Node

signal win
signal autoplay_sound(pitch: float)
signal ui_click_sound
signal score_changed(score: int)

var is_dragging: bool = false
var drag_cards: Array[Card] = []
var drag_views: Array[CardView] = []
var drag_origin := {
	"type": "",
	"col": -1,
	"start_index": -1
}
var drag_offset: Array[Vector2] = []
var has_won:bool = false

const CardViewScene: PackedScene = preload("res://scenes/CardView.tscn")
const stock_pos: Vector2 = Vector2(1000,20)
const waste_pos: Vector2 = Vector2(850,20)
const foundation_start_pos: Vector2 = Vector2(50,20)
const foundation_offset: Vector2 = Vector2 (120,0)
const MAX_WASTE_VISIBLE := 3
const tableau_start_pos : Vector2 = Vector2(50,200)
const tableau_x_step: int = 120
const tableau_y_step: int = 24
const drag_z: int = 1
const drag_scale := 1.1

@export var draw_cards: int = 0
@export var card_view_scene: PackedScene

var deck : Array[Card] = []

var tableau : Array = [[],[],[],[],[],[],[]]
var foundation : Array = [[],[],[],[]]
var stock : Array = []
var waste : Array = []

var card_to_view: Dictionary = {}

var stock_view: CardView = null
var waste_views: Array[CardView] = []
var foundation_views: Array[CardView] = []

var max_z: int = 0
var score: int = 0

var auto_play_running: bool = false
var auto_play_pitch: float = 1.0

func _ready() -> void:
	print("GAME: _ready")
	new_game()
	print("GAME: after new_game, stock size: ", stock.size())

func new_game() -> void:
	print("GAME: new_game")
	has_won = false
	_build_deck()
	_shuffle()
	_set_cards_on_field()
	_spawn_tableau_views()
	_spawn_stock_view()
	_spawn_foundation_views()

func restart_game() -> void:
	has_won = false
	_reset_score()
	is_dragging = false
	drag_cards.clear()
	drag_views.clear()
	drag_offset.clear()
	drag_origin["type"] = ""
	drag_origin["col"] = -1
	drag_origin["start_index"] = -1
	
	_clear_all_views()
	
	for i in range(tableau.size()):
		tableau[i].clear()
	for i in range(foundation.size()):
		foundation[i].clear()
	stock.clear()
	waste.clear()
	deck.clear()
	
	new_game()

func _reset_score() -> void:
	score = 0
	score_changed.emit(score)

func _add_score(delta: int) -> void:
	score += delta
	score_changed.emit(score)

func _build_deck() -> void:
	deck.clear()
	
	var suits = {
		"H": "red",
		"D": "red",
		"S": "black",
		"C": "black",
	}
	
	for suit in suits.keys():
		for rank in range(1,14):
			var id := "%s%02d" % [suit,rank]
			var name:= _get_card_name(suit,rank)
			
			var card:= Card.new(
				id,
				suit,
				rank,
				suits[suit],
				name,
				false
			)
			
			deck.append(card)

func _get_card_name(suit: String, rank: int)-> String:
	var rank_names = {
		1: "Ace",
		11: "Jack",
		12: "Queen",
		13: "King"
	}
	
	var rank_label : String
	if rank in rank_names:
		rank_label = rank_names[rank]
	else:
		rank_label = str(rank)
	
	var suit_label: String = ""
	match suit:
			"H": 
				suit_label = "Hearts"
			"D": 
				suit_label = "Diamonds"
			"S": 
				suit_label = "Spades"
			"C": 
				suit_label = "Clubs"
			_: 
				suit_label = "?"
	return "%s of %s" % [rank_label,suit_label]

func _shuffle() -> void:
	deck.shuffle()

func start_auto_play_to_foundation() -> void:
	if auto_play_running:
		return
	
	auto_play_running = true
	auto_play_pitch = 1.0
	_auto_play_step()

func _auto_play_step() -> void:
	if _auto_play_find_from_tableau():
		return
	
	if _auto_play_find_from_waste():
		return
	
	auto_play_running = false
	auto_play_pitch = 1.0
	print("Auto-play finished")

func _auto_play_find_from_tableau() -> bool:
	for col in range(tableau.size()):
		var pile: Array = tableau[col]
		if pile.is_empty():
			continue
		
		var top_card: Card = pile[pile.size() - 1]
		var f_index := _find_foundation_for_card(top_card)
		if f_index == -1:
			continue
		
		var view: CardView = card_to_view.get(top_card)
		if view == null:
			continue
		
		pile.remove_at(pile.size() - 1)
		if view != null:
			view.queue_free()
		card_to_view.erase(top_card)
		# animera från tableau till foundation
		_animate_card_to_foundation(top_card, view, f_index, func():
			# ---- logik som körs när tweenen är klar ----
			

			
			
			_flip_top_card_if_needed(col)
			_relayout_tableau_column(col)
			
			foundation[f_index].append(top_card)
			_update_foundation_view(f_index)
			_check_win_condition()
			
			_play_autoplay_sound()
		, func():
			# ---- efter logik & animation: nästa steg ----
			_auto_play_step()
		)
		
		return true
	
	return false

func _auto_play_find_from_waste() -> bool:
	if waste.is_empty():
		return false
	
	# bara top-kortet i waste är relevant
	var idx := waste.size() - 1
	var card: Card = waste[idx]
	var f_index := _find_foundation_for_card(card)
	if f_index == -1:
		return false
	
	var view: CardView = waste_views[idx]
	
	waste.remove_at(idx)
	waste_views.remove_at(idx)
	view.queue_free()
	_animate_card_to_foundation(card, view, f_index, func():
		# ---- logik efter tween ----	
		_update_waste_views()
		
		foundation[f_index].append(card)
		_update_foundation_view(f_index)
		_check_win_condition()
		
		_play_autoplay_sound()
		
	, func():
		_auto_play_step()
	)
	
	return true

func _play_autoplay_sound() -> void:
	autoplay_sound.emit(auto_play_pitch)
	auto_play_pitch += 0.05

func _set_cards_on_field() -> void:
	for i in range(tableau.size()):
		tableau[i].clear()
	stock.clear()
	waste.clear()
	for i in range(foundation.size()):
		foundation[i].clear()
	
	for pile_index in range(7):
		var pile_size := pile_index + 1
		for _i in range(pile_size):
			var card: Card = deck.pop_at(0)
			
			card.face_up = (_i == pile_size - 1)
			
			tableau[pile_index].append(card)
	
	stock = deck.duplicate()
	for card in stock:
		card.face_up = false
	deck.clear()

func _spawn_stock_view() -> void:
	print("GAME: _spawn_stock_view called, stock size: ", stock.size())
	if stock_view:
		stock_view.queue_free()
		stock_view = null
	
	if stock.is_empty():
		return
	
	var card: Card = stock[0]
	card.face_up = false
	
	var card_view := CardViewScene.instantiate() as CardView
	card_view.view_type = CardView.ViewType.STOCK
	add_child(card_view)
	card_view.set_card(card)
	card_view.position = stock_pos
	print("STOCK view rect after position:", card_view.get_global_rect())
	
	stock_view = card_view
	card_to_view[card] = card_view
	
	var err = stock_view.clicked.connect(_on_stock_clicked)
	print("connect clicked -> _on_stock_clicked err:", err)
	
func _spawn_foundation_views() -> void:
	for v in foundation_views:
		v.queue_free()
	foundation_views.clear()
	
	for i in range(foundation.size()):
		var view := CardViewScene.instantiate() as CardView
		view.view_type = CardView.ViewType.FOUNDATION
		add_child(view)
		view.position = foundation_start_pos + foundation_offset * i
		foundation_views.append(view)
	
		if foundation[i].is_empty():
			view.card = null
			view.refresh_from_card()
		else:
			var top_card: Card = foundation[i][foundation[i].size() - 1]
			view.set_card(top_card)
			card_to_view[top_card] = view

func _spawn_tableau_views() -> void:
	for col in range(tableau.size()):
		for row in range(tableau[col].size()):
			var card: Card = tableau[col][row]
			var view := CardViewScene.instantiate() as CardView
			add_child(view)
			view.set_card(card)
			
			view.position = Vector2(
				tableau_start_pos.x + col * tableau_x_step,
				tableau_start_pos.y + tableau[col].find(card) * tableau_y_step
			)
			view.z_index = row
			card_to_view[card] = view

func _clear_card_view() -> void:
	for v in waste_views:
		v.queue_free()
	waste_views.clear()

func _clear_all_views() -> void:
	for v in card_to_view.values():
		if is_instance_valid(v):
			v.queue_free()
	card_to_view.clear()
	
	if stock_view and is_instance_valid(stock_view):
		stock_view.queue_free()
	stock_view= null
	
	for v in waste_views:
		if is_instance_valid(v):
			v.queue_free()
		waste_views.clear()
		
	for v in foundation_views:
		if is_instance_valid(v):
			v.queue_free()
		foundation_views.clear()

func _add_waste_view(card: Card) -> void:
	var card_view := CardViewScene.instantiate() as CardView
	add_child(card_view)
	card_view.set_card(card)
	
	var index: int = waste.size() - 1
	
	card_view.position = waste_pos + Vector2(24 * index,0)
	
	card_to_view[card] = card_view
	waste_views.append(card_view)
	_update_waste_views()
	
func _update_waste_views() -> void:
	var start_index : int = max(0,waste_views.size() - MAX_WASTE_VISIBLE)
	
	for i in range(waste_views.size()):
		var view := waste_views[i]
		
		if i < start_index:
			view.visible = false
		else:
			view.visible = true
			var j:= i - start_index
			view.position = waste_pos + Vector2(24 * j,0)

func _update_foundation_view(f_index:int) -> void:
	var pile: Array = foundation[f_index]
	var view: CardView = foundation_views[f_index]
	
	if pile.is_empty():
		view.card = null
		view.refresh_from_card()
	else:
		var top_card: Card = pile[pile.size() - 1]
		view.set_card(top_card)
		card_to_view[top_card] = view

func _update_all_tableau_z() -> void:
	var z:= 0
	for col in range(tableau.size()):
		var pile: Array = tableau[col]
		for row in range(pile.size()):
			var card: Card = pile[row]
			var view: CardView = card_to_view.get(card)
			if view == null:
				continue
			
			view.z_index = z
			z += 1

func draw_from_stock() -> void:
	if stock.is_empty():
		if waste.is_empty():
			print("No cards left in stock or waste.")
			return
	
		print("Recycling waste back into stock.")
		
		_clear_card_view()
		
		while not waste.is_empty():
			var card: Card = waste.pop_back()
			card.face_up = false
			stock.push_front(card)
		
		_spawn_stock_view()
		return
	
	var count: int = draw_cards
	if count <= 0:
		count = 3 #Base is 3, add settings later to draw 1 or 3
	
	count = min(count, stock.size())
	
	for i in range(count):
		var card : Card = stock.pop_at(0)
		card.face_up = true
		waste.append(card)
		_add_waste_view(card)
		print("Drew card: ", card.card_name)
	
	if stock.is_empty():
		if stock_view:
			#stock_view.queue_free()
			stock_view.card = null
			stock_view.refresh_from_card()
	else:
		var top_card: Card = stock[0]
		top_card.face_up = false
		stock_view.set_card(top_card)
		card_to_view[top_card] = stock_view
	
	print("Drew ", count, " card(s). Stock: ", stock.size(), " Waste: ", waste.size())

func _on_stock_clicked(card:Card) -> void:
	print("GAME: _on_stock_clicked, card:", card)
	draw_from_stock()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = get_viewport().get_mouse_position()
		
		if event.double_click:
			#play_ui_click_sound()
			_on_mouse_double_click(pos)
			return
		
		if event.pressed:
			play_ui_click_sound()
			_on_mouse_down(event.position)
		else:
			_on_mouse_up(event.position)
	elif event is InputEventMouseMotion:
		_on_mouse_move(event.position)

func _on_mouse_down(pos: Vector2) -> void:
	#Click on stock pile
	if stock_view and stock_view.get_global_rect().has_point(pos):
		draw_from_stock()
		return
	
	#Drag from waste
	if _try_start_drag_from_waste(pos):
		return
	
	#Drag from foundation
	if _try_start_drag_from_foundation(pos):
		return
	
	#Drag from tabluea
	if _try_start_drag_from_tableau(pos):
		return

func _on_mouse_up(pos: Vector2) -> void:
	if not is_dragging:
		return
	
	if _try_drop_on_foundation(pos):
		_end_drag(true)
		return
	
	if _try_drop_on_tableau(pos):
		_end_drag(true)
	else:
		_cancel_drag()

func _on_mouse_move(pos: Vector2) -> void:
	if not is_dragging:
		return
	
	for i in range(drag_views.size()):
		var view: CardView = drag_views[i]
		var offset: Vector2 = drag_offset[i]
		view.pivot_offset = view.size / 2.0
		
		if not view.has_meta("orig_scale"):
			view.set_meta("orig_scale", view.scale)
		
		view.scale = Vector2(drag_scale,drag_scale)
		
		view.global_position = pos + offset
		view.z_index = 100

func _on_mouse_double_click(pos: Vector2) -> void:
	if is_dragging:
		is_dragging = false
		drag_cards.clear()
		drag_views.clear()
		drag_offset.clear()
		drag_origin["type"] = ""
		drag_origin["col"] = -1
		drag_origin["start_index"] = -1
	
	start_auto_play_to_foundation()
	
	#if _try_auto_move_waste_card_to_foundation(pos):
	#	return
	
	#if _try_auto_move_tableau_card_to_foundation(pos):
	#	return

func _try_auto_move_tableau_card_to_foundation(pos: Vector2) -> bool:
	for col in range(tableau.size()):
		var pile: Array = tableau[col]
		if pile.is_empty():
			continue
		var top_card: Card = pile[pile.size() - 1]
		var view: CardView = card_to_view.get(top_card)
		if view == null:
			continue
		
		if not view.get_global_rect().has_point(pos):
			continue
		
		if _auto_move_card_to_foundation_from_tableau(top_card,col):
			return true
		
	return false

func _try_auto_move_waste_card_to_foundation(pos: Vector2) -> bool:
	if waste_views.is_empty():
		return false
	
	var top_index:= waste_views.size() - 1
	var top_view: CardView = waste_views[top_index]
	if not top_view.get_global_rect().has_point(pos):
		return false
	
	var top_card: Card = waste[top_index]
	
	if _auto_move_card_to_foundation_from_waste(top_card):
		return true
	
	return false

func _try_start_drag_from_waste(pos: Vector2)-> bool:
	if waste_views.is_empty():
		return false
	
	var top_index:= waste_views.size() - 1
	var top_view: CardView = waste_views[top_index]
	
	if not top_view.get_global_rect().has_point(pos):
		return false
	
	var top_card: Card = waste[top_index]
	
	is_dragging = true
	drag_cards = [top_card]
	drag_views = [top_view]
	drag_origin["type"] = "waste"
	drag_origin["col"] = -1
	drag_origin["start_index"] = top_index
	
	drag_offset = [top_view.global_position - pos]
	
	#for v in drag_views:
	#	v.set_highlight(true)
	
	return true

func _try_start_drag_from_tableau(pos: Vector2) -> bool:
	for col in range(tableau.size()):
		var pile: Array = tableau[col]
		if pile.is_empty():
			continue
		
		for i in range(pile.size() -1, -1,-1):
			var card: Card = pile[i]
			if not card.face_up:
				continue
			
			var view: CardView = card_to_view.get(card)
			if view == null:
				continue
			
			if view.get_global_rect().has_point(pos):
				_start_drag_from_tableau_column(col, i, pos)
				return true
	for v in drag_views:
		v.set_highlight(true)
	return true

func _try_start_drag_from_foundation(pos: Vector2) -> bool:
	for f_index in range(foundation.size()):
		var pile: Array = foundation[f_index]
		if pile.is_empty():
			continue
		
		var view: CardView = foundation_views[f_index]
		if view == null:
			continue
		
		if not view.get_global_rect().has_point(pos):
			continue
		
		# Top-kortet i den foundation-pilen
		var card: Card = pile[pile.size() - 1]
		
		# Skapa en separat drag-view (placeholdern ligger kvar)
		var drag_view := CardViewScene.instantiate() as CardView
		add_child(drag_view)
		drag_view.set_card(card)
		drag_view.global_position = view.global_position
		
		is_dragging = true
		drag_cards = [card]
		drag_views = [drag_view]
		drag_origin["type"] = "foundation"
		drag_origin["col"] = f_index   # återanvänd "col" för foundation-index
		drag_origin["start_index"] = pile.size() - 1
		
		drag_offset = [drag_view.global_position - pos]
		
		# ev. highlight/visuals
		# _apply_drag_visuals()
		
		return true
	return false

func _try_drop_on_foundation(pos: Vector2) -> bool:
	if drag_cards.size() != 1:
		return false
	
	var moving_card: Card = drag_cards[0]
	
	for i in range(foundation.size()):
		var pile: Array = foundation[i]
		var view: CardView = foundation_views[i]
		
		if view == null:
			continue
		
		if not view.get_global_rect().has_point(pos):
			continue
		
		#Rule 1: If foundation is empty, only accept ace
		if pile.is_empty():
			if moving_card.rank != 1:
				return false
		
			_move_drag_card_to_foundation(i)
			_update_foundation_view(i)
		
		#Rule 2: suit + higher rank
		var top_card: Card = pile[pile.size() -1]
		
		if moving_card.suit != top_card.suit:
			return false
		if moving_card.rank != top_card.rank + 1:
			return false
		
		_move_drag_card_to_foundation(i)
		_update_foundation_view(i)	
		return true
	
	return false

func _try_drop_on_tableau(pos: Vector2) -> bool:
	var bottom_card: Card = drag_cards[0]
	
	for col in range(tableau.size()):
		var pile: Array = tableau[col]
		
		if pile.is_empty():
			if bottom_card.rank != 13:
				continue
			
			if _move_drag_stack_to_tableau(col):
				_relayout_tableau_column(col)
				return true
		else:
			var target_card: Card = pile[pile.size() - 1]
			var target_view: CardView = card_to_view.get(target_card)
			if target_view == null:
				continue
				
			if not target_view.get_global_rect().has_point(pos):
				continue
			
			if not _can_place_on_tableau(bottom_card, target_card):
				continue
			
			if _move_drag_stack_to_tableau(col):
				_relayout_tableau_column(col)
				return true
	
	return false

func _auto_move_card_to_foundation_from_waste(card: Card) -> bool:
	# Bara topp-kortet i waste får flyttas
	var idx := waste.find(card)
	if idx == -1 or idx != waste.size() - 1:
		return false
	
	var f_index := _find_foundation_for_card(card)
	if f_index == -1:
		return false
	
	
	# Ta bort dess view
	var view: CardView = waste_views[idx]

	waste.remove_at(idx)
	waste_views.remove_at(idx)
	view.queue_free()
	_animate_card_to_foundation(card, view,f_index, func():
		_update_waste_views()
	
		# Lägg i foundation
		foundation[f_index].append(card)
		_update_foundation_view(f_index)
		_check_win_condition()
	)
	return true

func _auto_move_card_to_foundation_from_tableau(card: Card, col: int) -> bool:
	var pile: Array = tableau[col]
	
	# Bara topp-kortet i kolumnen
	if pile.is_empty() or pile[pile.size() - 1] != card:
		return false

	var f_index := _find_foundation_for_card(card)
	if f_index == -1:
		return false

	# Ta bort kortet från tableau
	
	
	var view: CardView = card_to_view.get(card)

	pile.remove_at(pile.size() - 1)
	if view:
		view.queue_free()
	_animate_card_to_foundation(card, view, f_index, func():	
	# Vänd upp nytt toppkort om det finns
		_flip_top_card_if_needed(col)
		_relayout_tableau_column(col)
	
	# Lägg i foundation
		foundation[f_index].append(card)
		_update_foundation_view(f_index)
		_check_win_condition()
	)
	return true

func _find_foundation_for_card(card: Card) -> int:
	for i in range(foundation.size()):
		var pile: Array = foundation[i]
		
		if pile.is_empty():
			if card.rank == 1:
				return i
			else:
				continue
		else:
			var top_card: Card = pile[pile.size() - 1]
			if card.suit != top_card.suit:
				continue
			if card.rank != top_card.rank + 1:
				continue
			
			return i
	
	return -1

func _can_place_on_tableau(moving: Card, target:Card) -> bool:
	if moving.color == target.color:
		return false
	if moving.rank != target.rank -1:
		return false
	return true

func _move_drag_stack_to_tableau(dest_col: int) -> bool:
	if drag_origin["type"] == "waste":
		var idx: int = drag_origin["start_index"]
		if idx < 0 or idx >= waste.size():
			return false
		
		waste.remove_at(idx)
		var view: CardView = drag_views[0]
		waste_views.erase(view)
		_update_waste_views()
		for card in drag_cards:
			tableau[dest_col].append(card)
		
		return true
		
	if drag_origin["type"] == "tableau":
		var col: int = drag_origin["col"]
		var start_index: int = drag_origin["start_index"]
		if col < 0 and col >= tableau.size():
			return false
		
		var pile: Array = tableau[col]
		if start_index < 0 or start_index >= pile.size():
			return false
		
		var count_to_move := pile.size() - start_index
		for i in range(count_to_move):
			pile.remove_at(start_index)
		
		for card in drag_cards:
			tableau[dest_col].append(card)
		
		_flip_top_card_if_needed(col)
		_relayout_tableau_column(col)
		
		return true
	
	if drag_origin["type"] == "foundation":
		var f_index: int = drag_origin["col"]
		var pile: Array = foundation[f_index]
		if pile.is_empty():
			return false
		
		var moving_card: Card = drag_cards[0]
		
		var idx:= pile.find(moving_card)
		if idx != -1:
			pile.remove_at(idx)
		
		_update_foundation_view(f_index)
		
		var drag_view: CardView = drag_views[0]
		card_to_view[moving_card] = drag_view
		
		tableau[dest_col].append(moving_card)
		_relayout_tableau_column(dest_col)
		
		return true
	
	return false

func _move_drag_card_to_foundation(f_index: int) -> void:
	var moving_card: Card = drag_cards[0]
	var origin_type: String = drag_origin["type"]
	var origin_col: int = drag_origin["col"]
	var origin_start_index: int = drag_origin["start_index"]
	
	if origin_type == "waste":
		var idx:= waste.find(moving_card)
		if idx != -1:
			waste.remove_at(idx)
		
		if drag_views.size() > 0:
			var drag_view: CardView = drag_views[0]
			waste_views.erase(drag_view)
			drag_view.queue_free()
		
		#var view: CardView = drag_views[0]
		#waste_views.erase(view)
		
		_update_waste_views()
		_check_win_condition()
	
	elif origin_type == "tableau":
		if origin_col >= 0 and origin_col < tableau.size():
			var pile: Array = tableau[origin_col]
			
			var idx_pile := pile.find(moving_card)
			if idx_pile != -1:
				pile.remove_at(idx_pile)
			
			if drag_views.size() > 0:
				var drag_view: CardView = drag_views[0]
				drag_view.queue_free()
			
			_flip_top_card_if_needed(origin_col)
			_relayout_tableau_column(origin_col)
	
	foundation[f_index].append(moving_card)

func _start_drag_from_tableau_column(col: int, start_index:int, pos: Vector2) -> void:
	is_dragging = true
	drag_origin["type"] = "tableau"
	drag_origin["col"] = col
	drag_origin["start_index"] = start_index
	
	drag_cards.clear()
	drag_views.clear()
	drag_offset.clear()
	
	var pile: Array = tableau[col]
	
	for i in range(start_index, pile.size()):
		var card: Card = pile[i]
		var view: CardView = card_to_view.get(card)
		if view == null:
			continue
		
		drag_cards.append(card)
		drag_views.append(view)
		drag_offset.append(view.global_position - pos)
		view.z_index = 100
	_check_win_condition()

func _relayout_tableau_column(col:int) -> void:
	var pile: Array = tableau[col]
	for row in range(pile.size()):
		var card: Card = pile[row]
		var view: CardView = card_to_view.get(card)
		if view == null:
			continue
		
		view.position = Vector2(
			tableau_start_pos.x + col * tableau_x_step,
			tableau_start_pos.y + row * tableau_y_step
		)
		
		#view.move_to_front()
		_update_all_tableau_z()

func _flip_top_card_if_needed(col: int) -> void:
	var pile: Array = tableau[col]
	if pile.is_empty():
		return
	
	var top_card: Card = pile[pile.size() - 1]
	if not top_card.face_up:
		top_card.face_up = true
		var view: CardView = card_to_view.get(top_card)
		if view:
			view.refresh_from_card()

func _end_drag(success: bool) -> void:
	for v in drag_views:
		if v.has_meta("orig_scale"):
			v.scale = v.get_meta("orig_scale")
			v.pivot_offset = Vector2.ZERO
			v.remove_meta("orig_scale")
			v.set_highlight(false)
	#	v.z_index = 0
	
	is_dragging = false
	drag_cards.clear()
	drag_views.clear()
	drag_offset.clear()
	drag_origin["type"] = ""
	drag_origin["col"] = -1
	drag_origin["start_index"] = -1

func _cancel_drag() -> void:
	for v in drag_views:
		if v.has_meta("orig_scale"):
			v.scale = v.get_meta("orig_scale")
			v.pivot_offset = Vector2.ZERO
			v.remove_meta("orig_scale")
			v.set_highlight(false)
	#	v.z_index = 0
	if drag_origin["type"] == "waste":
		_update_waste_views()
	elif drag_origin["type"] == "tableau":
		var col: int = drag_origin["col"]
		_relayout_tableau_column(col)
	elif drag_origin["type"] == "foundation":
		if drag_views.size() > 0:
			drag_views[0].queue_free()
	
	_end_drag(false)

func _check_win_condition() -> void:
	if has_won:
		return
	
	for pile in tableau:
		if not pile.is_empty():
			return
		
		var total : int = 0
		for f in foundation:
			total += f.size()
		if total != 52:
			return
		
		has_won = true
		print("WIN!")
		win.emit()

func _animate_card_to_foundation(
	card: Card, 
	from_view: CardView, 
	f_index: int, 
	after_logic: Callable,
	next_step: Callable = Callable() ) -> void:
	var ghost := CardViewScene.instantiate() as CardView
	add_child(ghost)
	ghost.set_card(card)
	ghost.global_position = from_view.global_position
	ghost.z_index = 999
	
	var target_view: CardView = foundation_views[f_index]
	var target_pos := target_view.global_position
	
	var tween := create_tween()
	tween.tween_property(ghost, "global_position", target_pos, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	
	tween.finished.connect(func():
		ghost.queue_free()
		after_logic.call()
		if next_step.is_valid():
			next_step.call()
	)

func play_ui_click_sound() -> void:
	ui_click_sound.emit()
