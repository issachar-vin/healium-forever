LUA ?= luajit
export LUA

.PHONY: lint test build release version clean

lint:
	scripts/lint.sh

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
