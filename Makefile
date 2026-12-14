.PHONY: generate build test install install-cli install-claude clean

DERIVED := build

generate:
	xcodegen generate

build: generate
	xcodebuild -scheme Stache -configuration Debug -derivedDataPath $(DERIVED) build

test: generate
	xcodebuild -scheme Stache -derivedDataPath $(DERIVED) test

install: generate
	xcodebuild -scheme Stache -configuration Release -derivedDataPath $(DERIVED) build
	# Quit gracefully first so Stache saves open notes; pkill only if it's still running.
	-osascript -e 'if application "Stache" is running then tell application "Stache" to quit'
	-sleep 1
	-pkill -x Stache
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

clean:
	rm -rf $(DERIVED) Stache.xcodeproj
