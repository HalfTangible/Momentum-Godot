extends RefCounted
class_name SavePaths

## Single place for editor/debug versus exported save locations.

const EDITOR_SAVE_PATH := "res://saves/game.json"
const RELEASE_SAVE_PATH := "user://game.json"


static func default_save_path() -> String:
	if OS.has_feature("editor") or OS.has_feature("debug"):
		return EDITOR_SAVE_PATH
	return RELEASE_SAVE_PATH
