DEVICE ?= fr965
KEY_PATH ?= $(HOME)/.Garmin/developer_key.der

TEST_MATRIX_DEVICES ?= fr965 fenix7 vivoactive4s venusq2

.PHONY: help build release sim test-build test test-matrix export test-math assets keygen install-hooks check-secrets clean

help:
	@echo "QiblaPoint - Garmin Connect IQ Build Commands"
	@echo "  make install-hooks Enable local git pre-commit secret & signing-key guard"
	@echo "  make check-secrets Scan all tracked files for secrets, tokens, and signing keys"
	@echo "  make keygen        Generate 4096-bit RSA developer key (if missing)"
	@echo "  make build         Compile debug .prg for DEVICE (default: fr965)"
	@echo "  make release       Compile optimized release .prg for DEVICE (sideload ready)"
	@echo "  make sim           Build and launch app in the Connect IQ Simulator for DEVICE"
	@echo "  make test-build    Compile unit + integration test .prg for DEVICE"
	@echo "  make test          Run Monkey C unit + integration tests in Simulator for DEVICE"
	@echo "  make test-matrix   Run full test suite across representative watch geometries"
	@echo "  make export        Export signed multi-device bin/QiblaPoint.iq for Connect IQ Store"
	@echo "  make test-math     Run independent Python spherical trigonometry verification"
	@echo "  make assets        Regenerate store icons, hero banner, and UI preview screenshots"
	@echo "  make clean         Remove build artifacts"

keygen:
	@if [ -f "$(KEY_PATH)" ]; then \
		echo "Developer key already exists at $(KEY_PATH)"; \
	else \
		mkdir -p "$$(dirname "$(KEY_PATH)")"; \
		openssl genrsa -out "$(KEY_PATH).pem" 4096; \
		openssl pkcs8 -topk8 -inform PEM -outform DER -in "$(KEY_PATH).pem" -out "$(KEY_PATH)" -nocrypt; \
		rm -f "$(KEY_PATH).pem"; \
		chmod 600 "$(KEY_PATH)"; \
		echo "Created permanent developer key at $(KEY_PATH)"; \
		echo "IMPORTANT: Back up this key securely! It is required for all future Connect IQ updates."; \
	fi

build:
	@bash scripts/build.sh "$(DEVICE)"

release:
	@bash scripts/build.sh "$(DEVICE)" --release

sim: build
	@bash scripts/sim.sh "bin/QiblaPoint_$(DEVICE).prg" "$(DEVICE)"

test-build:
	@bash scripts/build.sh "$(DEVICE)" --test

test: test-build
	@bash scripts/sim.sh "bin/QiblaPoint_$(DEVICE)_test.prg" "$(DEVICE)" -t

test-matrix:
	@for dev in $(TEST_MATRIX_DEVICES); do \
		echo ""; \
		echo "========== Testing $$dev =========="; \
		bash scripts/build.sh "$$dev" --test || exit 1; \
		bash scripts/sim.sh "bin/QiblaPoint_$${dev}_test.prg" "$$dev" -t || exit 1; \
	done

export:
	@bash scripts/export_iq.sh bin/QiblaPoint.iq

test-math:
	@python3 scripts/verify_math.py

assets:
	@java scripts/generate_assets.java

install-hooks:
	@chmod +x .githooks/pre-commit scripts/check_secrets.py
	@git config core.hooksPath .githooks
	@echo "Installed git pre-commit secret guard (core.hooksPath = .githooks)"

check-secrets:
	@python3 scripts/check_secrets.py --all

clean:
	@rm -rf bin/ *.prg *.iq *.debug.xml
