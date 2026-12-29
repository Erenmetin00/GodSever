class_name HitEvent extends RefCounted
## One contact with its actors and place. Collected by HitScanner, resolved by CombatDirector.

var attacker: CombatActor
var defender: CombatActor
var action: ActionData
var request: HitRequest
var result: HitResult
var position: Vector3
## Movement of the weapon at the contact, world space, unit length.
var direction: Vector3
