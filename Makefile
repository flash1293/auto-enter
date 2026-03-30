BINARY = auto-enter
INSTALL_DIR = /usr/local/bin

build:
	swiftc -o $(BINARY) auto-enter.swift

install: build
	cp $(BINARY) $(INSTALL_DIR)/$(BINARY)

uninstall:
	rm -f $(INSTALL_DIR)/$(BINARY)

clean:
	rm -f $(BINARY)

.PHONY: build install uninstall clean
