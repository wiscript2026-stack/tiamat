extends SceneTree

# Collect licensing notices from the exact editor that produced the build.
func _init() -> void:
	var path := OS.get_cmdline_user_args()[0]
	var file := FileAccess.open(path,FileAccess.WRITE)
	if not file:
		push_error("Cannot write "+path)
		quit(1)
		return
	file.store_line("TIAMAT / TM-0978  |  Third-party notices\n")
	file.store_line("Godot Engine "+Engine.get_version_info().string+"\n")
	file.store_line(Engine.get_license_text())
	file.store_line("\nNoto Sans KR\n")
	file.store_line(FileAccess.get_file_as_string("res://art/ofl-kr.txt"))
	file.store_line("\nKeyboard recordings by G.M_Isaac / CC0 1.0")
	file.store_line("Retro Keyboard Keystroke — https://freesound.org/people/G.M_Isaac/sounds/860241/")
	file.store_line("Retro Enter Key — https://freesound.org/people/G.M_Isaac/sounds/860239/")
	file.store_line("https://creativecommons.org/publicdomain/zero/1.0/")
	file.store_line("32 kHz edits (d1.wav, d2.wav) from https://github.com/BrennenJohnston/openscad-assistive-forge/tree/main/public/sounds/keys")
	file.store_line("\nGodot third-party components\n")
	for component in Engine.get_copyright_info():
		file.store_line(component.name)
		for part in component.parts:
			for owner in part.copyright:
				file.store_line("  "+owner)
			file.store_line("  "+part.license)
		file.store_line("")
	var terms := Engine.get_license_info()
	for license in terms:
		file.store_line("\n"+license+"\n")
		file.store_line(terms[license])
	file.close()
	quit()
