extends Resource
## Zone IDs and scene paths are project data, not routing branches. Store paths
## rather than PackedScenes to avoid preloading scenes that call the router.
@export var scenes: Dictionary[String, String] = {}