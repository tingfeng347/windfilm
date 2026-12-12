CXX=clang++
build/film: main.mm $(wildcard *.hpp *.h)
	mkdir -p build
	$(CXX) -O2 -std=c++17 -fobjc-arc -framework Foundation -framework Metal main.mm -o $@
.PHONY: movie verify
movie: build/film
	./render.sh
verify:
	python3 -B verify.py
