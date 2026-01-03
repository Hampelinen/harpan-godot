extends Node

class_name Card

var id: String
var suit: String
var rank: int
var color: String
var card_name: String
var face_up: bool

func _init(_id: String, _suit: String, _rank: int, _color: String, _name: String, _face_up: bool) -> void:
	id = _id
	suit = _suit
	rank = _rank
	color = _color
	card_name = _name
	face_up = _face_up
