COBC ?= cobc
PROGRAM = PAYGUARD
SOURCE = src/$(PROGRAM).cbl
BINARY = bin/$(PROGRAM)

.PHONY: all build run test clean
all: build
build: $(BINARY)
$(BINARY): $(SOURCE)
	mkdir -p bin
	$(COBC) -x -free -Wall -Wextra -Wno-terminator -Wno-obsolete -o $@ $<
run: build
	bash ./run.sh
test: build
	bash ./tests/test_payguard.sh
clean:
	rm -f $(BINARY)
