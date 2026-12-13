.PHONY: generate build test install clean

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

clean:
	rm -rf $(DERIVED) Stache.xcodeproj
