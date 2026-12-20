# fangui — build, lint, test, install.
PREFIX ?= $(HOME)/.local
BINDIR ?= $(PREFIX)/bin
SOURCES := $(shell find src -name '*.cr') shard.yml

.PHONY: build setup lint test check install uninstall demo clean

build: bin/fangui

bin/fangui: $(SOURCES)
	@mkdir -p bin
	crystal build src/fangui.cr -o bin/fangui --release --no-debug

# Dev dependencies, the ameba binary and the pre-commit hook.
setup:
	shards install
	shards build ameba --release --no-debug
	git config core.hooksPath .githooks

lint:
	bin/ameba

test:
	crystal spec

check: lint test

install: bin/fangui
	install -d $(BINDIR)
	install -m 0755 bin/fangui $(BINDIR)/fangui

uninstall:
	rm -f $(BINDIR)/fangui

demo: bin/fangui
	bin/fangui --demo

clean:
	rm -f bin/fangui
