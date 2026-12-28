extends Node3D

## What a reload sequence (zee_reload_sequence.gd) has in sight this frame: one part per track, built in code on first
## use and stood in the holder's space by GameSpice Sim (`GSSimReloadSequence.show_plain`). Preloaded by path (no
## class_name), as the sequence is.

const ReloadParts := preload("zee_reload_parts.gd")

## Called on every part built, so it draws as the view model does (no shadow, sorted over the world).
var on_top: Callable
## The sequence whose parts these are.
var seq: RefCounted
var _nodes: Dictionary = {}


## The part of track [param i], asked for when it is first in sight; null for a part nobody builds.
func _build(i: int) -> Node3D:
	var node := ReloadParts.build(seq.props[i].part)
	if node == null:
		return null
	add_child(node)
	if on_top.is_valid():
		on_top.call(node)
	_nodes[i] = node
	return node


## How many parts named [param part] are drawn now; every part when empty.
func shown(part: StringName = &"") -> int:
	var n := 0
	for k: Variant in _nodes:
		var node: Node3D = _nodes[k]
		if node.visible and (part == &"" or node.get_meta(&"part", &"") == part):
			n += 1
	return n
