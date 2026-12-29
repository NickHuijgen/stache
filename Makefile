.PHONY: generate build test icon install install-cli install-claude screenshot review-app clean

DERIVED := build

# Without Configs/Local.xcconfig (your Team ID) the app is signed ad hoc, so a fresh clone
# builds without an Apple account. macOS may then ask for clipboard access again after a rebuild.
SIGNING := $(if $(wildcard Configs/Local.xcconfig),,DEVELOPMENT_TEAM= CODE_SIGN_IDENTITY=-)

generate:
	xcodegen generate

# Build and test print only errors, warnings and the result; the full log is in build/xcodebuild.log.
# Agents run them plain: a pipe after an excluded command puts it back in the sandbox (decision 052).
SHELL := /bin/bash
XCODE_LOG := $(DERIVED)/xcodebuild.log
# Skips Xcode's own CoreSimulator/plug-in complaints, which say nothing about Stache.
XCODE_SUMMARY := awk '!/CoreSimulator|DVTPlugIn/ && /error:|warning:|✘|Test run with|\*\* (BUILD|TEST) /'

build: generate
	@mkdir -p $(DERIVED)
	set -o pipefail; xcodebuild -scheme Stache -configuration Debug -derivedDataPath $(DERIVED) $(SIGNING) build 2>&1 \
		| tee $(XCODE_LOG) | $(XCODE_SUMMARY)

test: generate
	@mkdir -p $(DERIVED)
	set -o pipefail; xcodebuild -scheme Stache -derivedDataPath $(DERIVED) $(SIGNING) test 2>&1 \
		| tee $(XCODE_LOG) | $(XCODE_SUMMARY)

# Redraws the app icon from Stache/App/MustacheShape.swift (decision 053). Commit the result.
ICONSET := Stache/Resources/Assets.xcassets/AppIcon.appiconset
icon:
	@mkdir -p $(DERIVED) $(ICONSET)
	swiftc -O -module-cache-path $(DERIVED)/ModuleCache -o $(DERIVED)/make-icon scripts/icon/main.swift Stache/App/MustacheShape.swift
	$(DERIVED)/make-icon $(ICONSET) docs/images/icon.png

install: generate
	xcodebuild -scheme Stache -configuration Release -derivedDataPath $(DERIVED) $(SIGNING) build
	# Quit gracefully first so Stache saves open notes; pkill only if it's still running.
	# By bundle ID and path: the review copy (decision 047) is also called Stache and must keep running.
	-osascript -e 'with timeout of 3 seconds' -e 'if application id "app.stache.Stache" is running then tell application id "app.stache.Stache" to quit' -e 'end timeout'
	-sleep 1
	-pkill -f /Applications/Stache.app/Contents/MacOS/Stache
	rm -rf /Applications/Stache.app
	cp -R $(DERIVED)/Build/Products/Release/Stache.app /Applications/
	open /Applications/Stache.app
	$(MAKE) install-cli install-claude

# The `stache` command ships inside the app; link it onto the PATH (decision 038).
BIN_DIR ?= $(HOME)/.local/bin
install-cli:
	mkdir -p "$(BIN_DIR)"
	ln -sf /Applications/Stache.app/Contents/Helpers/stache "$(BIN_DIR)/stache"

# Copy the Claude Code skill into every Claude Code config folder that exists.
install-claude:
	@for dir in "$$CLAUDE_CONFIG_DIR" "$(HOME)/.claude" $(HOME)/.claude-*; do \
		if [ -n "$$dir" ] && [ -d "$$dir" ]; then \
			mkdir -p "$$dir/skills/stache" && \
			cp Integrations/claude-code/skills/stache/SKILL.md "$$dir/skills/stache/SKILL.md" && \
			echo "Installed the stache skill in $$dir"; \
		fi; \
	done

# Retake the README screenshot (docs/images/drawer.png) with demo data (decision 040).
screenshot: install
	scripts/screenshot/take.sh

# Build the review copy that reviewer agents test (decision 047): scripts/review/review-app.sh.
review-app:
	scripts/review/review-app.sh build

clean:
	rm -rf $(DERIVED) Stache.xcodeproj
