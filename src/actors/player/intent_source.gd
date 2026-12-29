@abstract class_name IntentSource extends Node
## Where a player's intent comes from: device, recording or test script.

var buffer: InputBuffer = InputBuffer.new()


## Called by Player once per physics tick, before anything else. Must also age the buffer.
@abstract func sample() -> PlayerIntent
