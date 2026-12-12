CXX=clang++
CXXFLAGS=-O3 -std=c++17 -fobjc-arc
build/film: main.mm $(wildcard *.hpp *.h)
	mkdir -p build
	$(CXX) $(CXXFLAGS) -framework Foundation -framework Metal main.mm -o $@

.PHONY: movie verify audio contacts sheet
# Two images per shot, in reading order. Use only frames decoded from the film.
SHEET_IN=out/回敲-4K.mp4
SHEET_OUT=out/frames.jpg
PICKS=eq(n\,24)+eq(n\,112)+eq(n\,141)+eq(n\,198)+eq(n\,332)+eq(n\,400)+eq(n\,459)+eq(n\,556)+eq(n\,645)+eq(n\,679)
movie: build/film audio/mix.wav
	./render.sh
	$(MAKE) sheet
sheet:
	ffmpeg -v error -nostdin -y -threads 3 -filter_threads 2 -i "$(SHEET_IN)" -an -vf \
	'select=$(PICKS),scale=1022:438:flags=lanczos:in_color_matrix=bt709:out_color_matrix=bt601,setsar=1,tile=2x5:padding=6:margin=6:color=black' \
	-frames:v 1 -q:v 1 -update true "$(SHEET_OUT)"
audio: audio/mix.wav
audio/mix.wav: audio/sound.py beats.h
	uv run --no-project audio/sound.py
build/contacts: contacts.mm $(wildcard *.hpp *.h)
	mkdir -p build
	$(CXX) $(CXXFLAGS) -framework Foundation -framework Metal contacts.mm -o $@
contacts: build/contacts
	mkdir -p out
	build/contacts > build/contacts.json
	mv build/contacts.json out/contacts.json
verify: contacts
	python3 -B verify.py
