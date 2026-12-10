.PHONY: generate build test install clean

DERIVED := build

generate:
	xcodegen generate

build: generate
	xcodebuild -scheme Stash -configuration Debug -derivedDataPath $(DERIVED) build

test: generate
	xcodebuild -scheme Stash -derivedDataPath $(DERIVED) test

install: generate
	xcodebuild -scheme Stash -configuration Release -derivedDataPath $(DERIVED) build
	-pkill -x Stash
	rm -rf /Applications/Stash.app
	cp -R $(DERIVED)/Build/Products/Release/Stash.app /Applications/
	open /Applications/Stash.app

clean:
	rm -rf $(DERIVED) Stash.xcodeproj
