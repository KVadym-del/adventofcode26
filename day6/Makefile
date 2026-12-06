RIO_VERSION := 0.1.0
RIO_SHARED  := vendor/rio-$(RIO_VERSION)-linux-shared-portable/lib
RIO_STATIC  := vendor/rio-$(RIO_VERSION)-linux-static/lib

LDFLAGS ?= -s -Wl,-z,noseparate-code -Wl,--build-id=none

.PHONY: all clean
all: day6

build/main.o: src/main.asm src/rio.inc src/part2.inc
	@mkdir -p build
	fasm src/main.asm $@

day6: build/main.o
	$(CC) $(LDFLAGS) -o $@ $< -L$(RIO_SHARED) -lrio -Wl,-rpath,'$$ORIGIN/$(RIO_SHARED)'

day6-static: build/main.o
	$(CC) $(LDFLAGS) -Wl,--gc-sections -o $@ $< -L$(RIO_STATIC) -lrio -l:libstdc++.a -static-libgcc -luring

clean:
	rm -rf build day6 day6-static
