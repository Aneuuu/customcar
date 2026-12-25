GODOT ?= godot
BLENDER ?= blender

.PHONY: data models import accept run shots

data:
	python3 tools/gen_data.py
	python3 tools/gen_ui_svg.py

models:
	$(BLENDER) --background --factory-startup --python-exit-code 1 --python art_src/blender/scripts/build_all.py

import:
	$(GODOT) --headless --path . --import

accept:
	$(GODOT) --headless --fixed-fps 120 --path . res://tests/acceptance.tscn

run:
	$(GODOT) --path .

shots:
	$(GODOT) --path . res://tests/screenshot.tscn
