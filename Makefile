# Thin compatibility shim delegating to Pure-Omega build.om (Omega 2.0.3+).
OMC ?= omc

.PHONY: all cli ui spv2mp4 cpu-worker vk-worker flux3-worker moss-worker wan22-worker ltx25-worker gpu-workers omav-tool tools test release clean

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

vk-worker: build
	OMC=$(OMC) ./build vk-worker

flux3-worker: build
	OMC=$(OMC) ./build flux3-worker

moss-worker: build
	OMC=$(OMC) ./build moss-worker

wan22-worker: build
	OMC=$(OMC) ./build wan22-worker

ltx25-worker: build
	OMC=$(OMC) ./build ltx25-worker

gpu-workers: build
	OMC=$(OMC) ./build gpu-workers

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
