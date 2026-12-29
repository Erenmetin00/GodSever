class_name SaveReading extends RefCounted
## What came out of a save file.

var status: SaveFormat.Status = SaveFormat.Status.MISSING
## Version in the file, before migration. 0 = unknown.
var version: int = 0
## Already in the newest version. Empty unless the status is OK.
var content: Dictionary = {}
## The save itself was missing or damaged.
var is_backup: bool = false


func is_ok() -> bool:
	return status == SaveFormat.Status.OK
