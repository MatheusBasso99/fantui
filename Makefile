# fantui — build, lint, test, install.
PREFIX ?= $(HOME)/.local
BINDIR ?= $(PREFIX)/bin
SOURCES := $(shell find src -name '*.cr') shard.yml
# libgc and pcre2 are linked statically: the root daemon must not load
# libraries from Homebrew's user-writable prefix.
LIBGC_A    ?= $(shell brew --prefix bdw-gc 2>/dev/null || echo /opt/homebrew/opt/bdw-gc)/lib/libgc.a
LIBPCRE2_A ?= $(shell brew --prefix pcre2 2>/dev/null || echo /opt/homebrew/opt/pcre2)/lib/libpcre2-8.a
STATIC_DIR := build/static-libs
# -Dwithout_mt: the classic one-thread scheduler. Crystal's default one starts
# a monitor thread that wakes 100 times a second; fantui only needs fibers.
# Measured in bench/README.md: 11 threads -> 1, -0.3 to -0.5 MB, -30% CPU.
CRYSTAL_FLAGS ?= --release --no-debug -Dwithout_mt

.PHONY: build setup lint test check install uninstall demo demo-gif clean

build: bin/fantui

bin/fantui: $(SOURCES)
	@mkdir -p bin $(STATIC_DIR)
	ln -sf $(LIBGC_A) $(LIBPCRE2_A) $(STATIC_DIR)/
	crystal build src/main.cr -o bin/fantui $(CRYSTAL_FLAGS) --link-flags "-L$(abspath $(STATIC_DIR))"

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

install: bin/fantui
	install -d $(BINDIR)
	install -m 0755 bin/fantui $(BINDIR)/fantui

uninstall:
	rm -f $(BINDIR)/fantui

demo: bin/fantui
	bin/fantui --demo

# The README's GIF: vhs records assets/demo.tape (about 5 minutes), then ffmpeg
# crops the margin vhs leaves around the terminal (the crop matches the tape's
# Width, Height and FontSize), drops repeated frames and encodes assets/demo.gif.
demo-gif: bin/fantui
	rm -rf build/demo && mkdir -p build/demo
	vhs assets/demo.tape
	ffmpeg -v error -y -framerate 20 -i build/demo/frames/frame-text-%05d.png \
	  -vf "crop=1170:666:15:7,mpdecimate=hi=1:lo=1:frac=0,split[a][b];[a]palettegen=stats_mode=full[p];[b][p]paletteuse=dither=none:diff_mode=rectangle" \
	  -fps_mode vfr -loop 0 assets/demo.gif

clean:
	rm -rf bin/fantui build
