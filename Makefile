LUA ?= luajit
export LUA

.PHONY: test build release version clean

test:
	scripts/test.sh

build:
	scripts/build.sh

release:
	scripts/release.sh

version:
	@scripts/version.sh

clean:
	rm -rf release
