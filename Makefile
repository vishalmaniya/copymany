APP := build/CopyMany.app
INSTALL_DIR := /Applications

# With only the Command Line Tools installed, Swift Testing isn't on the default search path.
CLT := /Library/Developer/CommandLineTools
ifeq ($(shell xcode-select -p),$(CLT))
FW := $(CLT)/Library/Developer/Frameworks
TEST_FLAGS := -Xswiftc -F$(FW) -Xswiftc -Xfrontend -Xswiftc -disable-cross-import-overlays -Xlinker -F$(FW) -Xlinker -rpath -Xlinker $(FW) \
	-Xlinker -rpath -Xlinker $(CLT)/Library/Developer/usr/lib
endif

.PHONY: app run install zip icon clean test screenshots release

app:
	./scripts/build-app.sh

run: app
	-pkill -x CopyMany
	open $(APP)

install: app
	-pkill -x CopyMany
	rm -rf "$(INSTALL_DIR)/CopyMany.app"
	cp -R $(APP) "$(INSTALL_DIR)/"
	open "$(INSTALL_DIR)/CopyMany.app"
	@echo "✓ Installed to $(INSTALL_DIR)/CopyMany.app"

zip: app
	cd build && rm -f CopyMany.zip && ditto -c -k --keepParent CopyMany.app CopyMany.zip
	@echo "✓ build/CopyMany.zip"

# Uses a throwaway data folder with a broken history file in it, to check that nothing is lost.
test:
	rm -rf build/test-data && mkdir -p build/test-data/images
	echo 'not json' > build/test-data/history.json && touch build/test-data/images/keep.png
	COPYMANY_DATA_DIR="$(CURDIR)/build/test-data" swift test $(TEST_FLAGS)

screenshots:
	swift build
	rm -rf build/demo-data
	COPYMANY_DATA_DIR="$(CURDIR)/build/demo-data" COPYMANY_SCREENSHOTS="$(CURDIR)/docs/screenshots" "$$(swift build --show-bin-path)/CopyMany"

# Universal, signed and notarized. Needs an Apple Developer account: see docs/RELEASING.md.
release:
	./scripts/release.sh

icon:
	./scripts/make-icon.sh

clean:
	rm -rf .build build
