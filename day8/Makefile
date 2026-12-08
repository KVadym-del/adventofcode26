TL     ?= tl
LUAJIT ?= luajit

ifeq ($(OS),Windows_NT)
SHELL      := cmd.exe
REMOVE_DIR  = if exist $(1) rmdir /s /q $(1)
else
REMOVE_DIR  = rm -rf $(1)
endif

SOURCES := $(wildcard src/*.tl)
OUTPUTS := $(SOURCES:src/%.tl=build/%.lua)

.PHONY: all run test clean
all: $(OUTPUTS)

build:
	mkdir build

build/%.lua: src/%.tl types/ffi.d.tl tlconfig.lua | build
	$(TL) gen --check -o $@ $<

run: all
	$(LUAJIT) build/main.lua $(INPUT)

test: all
	$(LUAJIT) build/test.lua

clean:
	$(call REMOVE_DIR,build)
