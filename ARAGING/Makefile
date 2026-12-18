COBC ?= cobc
PROGRAM = ARAGING
SOURCE = src/$(PROGRAM).cbl
BINARY = bin/$(PROGRAM)

.PHONY: all build run test clean
all: build
build: $(BINARY)
$(BINARY): $(SOURCE)
	mkdir -p bin output
	$(COBC) -x -free -Wall -Wextra -Wno-terminator -Wno-obsolete -o $@ $<
run: build
	mkdir -p output
	bash ./run.sh
test: build
	bash ./tests/test_araging.sh
clean:
	rm -f $(BINARY)
	rm -f output/aging_by_customer.dat output/rejected_invoices.dat
