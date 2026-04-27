SCRIPT   := lm-sync.sh
DEST_DIR := /usr/local/bin
DEST     := $(DEST_DIR)/$(SCRIPT)

.PHONY: install uninstall

install:
	cp $(SCRIPT) $(DEST)
	chmod +x $(DEST)
	@echo "Installed to $(DEST)"

uninstall:
	rm -f $(DEST)
	@echo "Removed $(DEST)"
