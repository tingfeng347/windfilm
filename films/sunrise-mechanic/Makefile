CXX=clang++
NATIVE=-O2 -std=c++17 -fobjc-arc -framework Foundation -framework CoreText -framework Metal -framework AppKit
DEPS=main.mm $(wildcard *.hpp) shared.h

build/film: $(DEPS)
	mkdir -p build
	$(CXX) $(NATIVE) main.mm -o $@

build/portrait: $(DEPS) poster.metal
	mkdir -p build
	$(CXX) $(NATIVE) -DKEY_ART main.mm -o $@

build/cover: cover.mm
	mkdir -p build
	$(CXX) -O2 -std=c++17 -fobjc-arc -framework AppKit cover.mm -o $@

.PHONY: cover movie preview verify sound bundle
cover: build/portrait build/cover
	mkdir -p out
	build/portrait 4096 2160 48 0 2 list 117 281 | build/cover

movie: build/film
	./render.sh

verify:
	python3 -B verify.py

sound:
	uv run --no-project --script audio/mix.py --stems

preview: build/film
	./render.sh preview

bundle:
	python3 -B bundle.py
