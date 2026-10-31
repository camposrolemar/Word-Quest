class_name TouchDirectionPad
extends AnalogJoystick
## Compatibility alias for the new circular joystick.
##
## The production HUD and the touch tests historically referred to the movement
## control as `TouchDirectionPad`. Keeping this name as a subclass of
## `VirtualJoystick` lets both old and new callers resolve the node without
## changing the scene's node name or breaking either side's type checks.
pass
