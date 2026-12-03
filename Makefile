SDK := $(shell cat "$(HOME)/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")
KEY ?= developer_key.der
MONKEYC = "$(SDK)/bin/monkeyc" -f monkey.jungle -d fr965 -y $(KEY) -w -l 2

.PHONY: build run test seed
build: $(KEY)
	$(MONKEYC) -r -o bin/airmrt.prg
run: build
	open -a "$(SDK)/bin/ConnectIQ.app" && sleep 5 && "$(SDK)/bin/monkeydo" bin/airmrt.prg fr965
test: $(KEY)
	$(MONKEYC) -t -o bin/mrt-test.prg
	open -a "$(SDK)/bin/ConnectIQ.app" && sleep 5 && "$(SDK)/bin/monkeydo" bin/mrt-test.prg fr965 -t | tee bin/test.log; grep -q "^PASSED" bin/test.log
# Refresh the timetable bundled into the app.
seed:
	python3 tools/fetch_timetable.py --days 60 --seed resources/json
$(KEY):
	openssl genrsa 4096 | openssl pkcs8 -topk8 -inform PEM -outform DER -nocrypt -out $(KEY)
