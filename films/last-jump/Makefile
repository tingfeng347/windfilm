CXX=clang++
build/film: main.mm camera.hpp ship.hpp fleet.hpp
	mkdir -p build
	$(CXX) -O3 -std=c++17 -fobjc-arc -framework Foundation -framework Metal main.mm -o $@

build/cover: cover.mm
	mkdir -p build
	$(CXX) -O2 -std=c++17 -fobjc-arc -framework AppKit cover.mm -o $@

.PHONY: cover movie verify
cover: build/film build/cover
	mkdir -p out
	build/film 2048 1080 12 200 1 | build/cover

movie: build/film
	./render.sh

verify:
	python3 -B verify.py
