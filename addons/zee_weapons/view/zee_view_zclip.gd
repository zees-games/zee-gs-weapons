@tool
extends RefCounted

## The wall fallback where [ZeeViewOverlay] cannot draw (the web): each view material squashes its clip-space depth towards the near plane,
## so a wall never hides the weapon and its parts still hide one another. Always on there: no second pass, and warm-up compiles the one variant.
## No class_name: preload by path.

## Low enough that the far end of a long gun stays nearer than a wall the player's body can reach.
const SCALE := 0.1


## Sets it on every material drawn under [param root].
static func apply(root: Node) -> void:
	GSSimRigHooks.zee_zclip(root)


