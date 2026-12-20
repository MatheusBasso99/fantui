# fangui — build, lint, test, install.
PREFIX ?= $(HOME)/.local
BINDIR ?= $(PREFIX)/bin
SOURCES := $(shell find src -name '*.cr') shard.yml
# libgc and pcre2 are linked statically: the root daemon must not load
# libraries from Homebrew's user-writable prefix.
LIBGC_A    ?= $(shell brew --prefix bdw-gc 2>/dev/null || echo /opt/homebrew/opt/bdw-gc)/lib/libgc.a
LIBPCRE2_A ?= $(shell brew --prefix pcre2 2>/dev/null || echo /opt/homebrew/opt/pcre2)/lib/libpcre2-8.a
STATIC_DIR := build/static-libs
# -Dwithout_mt: the classic one-thread scheduler. Crystal's default one starts
# a monitor thread that wakes 100 times a second; fangui only needs fibers.
# Measured in bench/README.md: 11 threads -> 1, -0.3 to -0.5 MB, -30% CPU.
CRYSTAL_FLAGS ?= --release --no-debug -Dwithout_mt

.PHONY: build setup lint test check install uninstall demo clean

build: bin/fangui

bin/fangui: $(SOURCES)
	@mkdir -p bin $(STATIC_DIR)
	ln -sf $(LIBGC_A) $(LIBPCRE2_A) $(STATIC_DIR)/
	crystal build src/fangui.cr -o bin/fangui $(CRYSTAL_FLAGS) --link-flags "-L$(abspath $(STATIC_DIR))"

# Dev dependencies, the ameba binary and the pre-commit hook.
setup:
	shards install
	shards build ameba --release --no-debug
	git config core.hooksPath .githooks

lint:
	bin/ameba

test:
	crystal spec -Dwithout_mt

check: lint test

install: bin/fangui
	install -d $(BINDIR)
	install -m 0755 bin/fangui $(BINDIR)/fangui

uninstall:
	rm -f $(BINDIR)/fangui

demo: bin/fangui
	bin/fangui --demo

clean:
	rm -rf bin/fangui build
