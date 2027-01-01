.DEFAULT_GOAL := help

GODOT ?= godot
LSP_PORT ?= 6005
PRESET ?= Linux x86_64
EXPORT_PATH ?= builds/UtseiBody.x86_64

.PHONY: help import editor lsp run build test

help: ## Show available make commands
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z_-]+:.*## / {printf "  %-10s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

import: ## Import project assets in headless mode
	$(GODOT) --headless --path . --import

editor: ## Open the project in Godot Editor
	$(GODOT) --path . --editor

lsp: ## Run the GDScript language server for external editors
	$(GODOT) --headless --path . --editor --lsp-port $(LSP_PORT)

run: import ## Run the companion
	$(GODOT) --path .

build: import ## Export a release using PRESET and EXPORT_PATH
	mkdir -p "$(dir $(EXPORT_PATH))"
	$(GODOT) --headless --path . --export-release "$(PRESET)" "$(abspath $(EXPORT_PATH))"

test: import ## Run headless animation checks
	$(GODOT) --headless --path . --script res://tests/clap.gd
	$(GODOT) --headless --path . --script res://tests/landing.gd
	$(GODOT) --headless --path . --script res://tests/generated_motion.gd
	$(GODOT) --headless --path . --script res://tests/speech_motion.gd
	$(GODOT) --headless --path . --script res://tests/camera_gaze.gd
	$(GODOT) --headless --path . --script res://tests/interaction.gd
