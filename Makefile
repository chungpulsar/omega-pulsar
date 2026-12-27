# Thin compatibility shim delegating to Pure-Omega build.om (Omega 2.0.3+).
OMC ?= omc

.PHONY: all cli ui spv2mp4 cpu-worker omav-tool tools test release clean

build: build.om
	$(OMC) --out build < build.om

all: build
	OMC=$(OMC) ./build all

cli: build
	OMC=$(OMC) ./build cli

ui: build
	OMC=$(OMC) ./build ui

spv2mp4: build
	OMC=$(OMC) ./build spv2mp4

cpu-worker: build
	OMC=$(OMC) ./build cpu-worker

omav-tool: build
	OMC=$(OMC) ./build omav-tool

tools: build
	OMC=$(OMC) ./build tools

test: build
	OMC=$(OMC) ./build test

release: build
	OMC=$(OMC) ./build release

clean: build
	OMC=$(OMC) ./build clean
