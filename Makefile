APP := build/ClipStack.app
INSTALL_DIR := /Applications

.PHONY: app run install zip icon clean

app:
	./scripts/build-app.sh

run: app
	-pkill -x ClipStack
	open $(APP)

install: app
	-pkill -x ClipStack
	rm -rf "$(INSTALL_DIR)/ClipStack.app"
	cp -R $(APP) "$(INSTALL_DIR)/"
	open "$(INSTALL_DIR)/ClipStack.app"
	@echo "✓ Installed to $(INSTALL_DIR)/ClipStack.app"

zip: app
	cd build && rm -f ClipStack.zip && ditto -c -k --keepParent ClipStack.app ClipStack.zip
	@echo "✓ build/ClipStack.zip"

icon:
	./scripts/make-icon.sh

clean:
	rm -rf .build build
