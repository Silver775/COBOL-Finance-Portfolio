COBC ?= cobc
PROGRAM := BANKRECON
SOURCE := src/$(PROGRAM).cbl
BINARY := bin/$(PROGRAM)

.PHONY: all run test clean
all: $(BINARY)

$(BINARY): $(SOURCE)
	mkdir -p bin output
	$(COBC) -x -free -Wall -Wextra -Wno-terminator -Wno-obsolete -I src -o $@ $<

run: all
	bash ./run.sh

test: all
	bash ./tests/test_bankrecon.sh

clean:
	rm -f $(BINARY) output/reconciliation_report.dat
