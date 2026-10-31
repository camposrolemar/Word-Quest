class_name ReviewPaths
extends RefCounted
## Where review screenshots go: **outside** `res://`, in a sibling of the project folder.
##
## Anything written under `res://` is inside Godot's resource tree, so a review screenshot gets
## imported as a texture, given a `.import` sidecar and an entry in `.godot/imported`, and rescanned
## every time the editor or `--import` runs. 117 screenshots under `docs/` were doing exactly that for
## images the game never loads. The project root *is* the repository root, so "outside `res://`" means
## beside it:
##
##     C:\Maglambing-Word-Quest        (project, res://)
##     C:\Maglambing-Word-Quest-review\world_screens\...   (review only, never imported)
##
## The path is derived from the project rather than hard-coded, so a clone or a worktree elsewhere
## writes to its own sibling instead of back into this drive path. `WORD_QUEST_REVIEW_ROOT` overrides
## it outright, for when the review tree lives on another drive or a build machine wants one location.
##
## These are plain functions on a `RefCounted`, not autoloads: the capture tools run under
## `--script`, where autoloads are not registered.

const SUFFIX: String = "-review"
const ROOT_ENV: String = "WORD_QUEST_REVIEW_ROOT"


## The review root: `<project parent>/<project name>-review`, e.g. `C:/Maglambing-Word-Quest-review`.
static func root() -> String:
	var forced: String = OS.get_environment(ROOT_ENV).strip_edges()
	if not forced.is_empty():
		return forced.replace("\\", "/").trim_suffix("/")
	var project: String = ProjectSettings.globalize_path("res://").replace("\\", "/").trim_suffix("/")
	if project.is_empty():
		push_error("ReviewPaths: cannot resolve 'res://' to a filesystem path.")
		return ""
	var parent: String = project.get_base_dir().trim_suffix("/")
	return "%s/%s%s" % [parent, project.get_file(), SUFFIX]


## The twenty production shots and every before/after pair.
static func world_screens() -> String:
	return "%s/world_screens" % root()


## The older prototype capture set.
static func prototype_screens() -> String:
	return "%s/prototype_screens" % root()


## The 2D UI capture set, which used to land in the (gitignored) `build/screenshots`.
static func build_screenshots() -> String:
	return "%s/build/screenshots" % root()
