.PHONY: dev test wasm content balance replays web-test e2e build types deploy

wasm:
	cargo build -p ffs-wasm --target wasm32-unknown-unknown --release
	wasm-bindgen --target web --out-dir web/src/wasm target/wasm32-unknown-unknown/release/ffs_wasm.wasm

types:
	cargo test -p ffs-core --test engine -- --list >/dev/null  # ts-rs exports on `cargo test`

dev: wasm
	cd web && npm run dev

content:
	cargo run -q -p ffs-cli -- content validate

balance:
	cargo run -q --release -p ffs-cli -- bot --runs 400 --assert

# Regenerate the replay corpus (do this in the same commit as any intentional rules/content change).
replays:
	rm -f tests/replays/*.json
	for s in 1 2 3 4 5 6 7 8; do cargo run -q --release -p ffs-cli -- record --strategy clever --seed $$s --out tests/replays/clever_$$s.json; done
	for s in 11 12 13 14; do cargo run -q --release -p ffs-cli -- record --strategy random --seed $$s --out tests/replays/random_$$s.json; done
	for s in 21 22; do cargo run -q --release -p ffs-cli -- record --strategy lazy --seed $$s --out tests/replays/lazy_$$s.json; done

web-test:
	cd web && npm test

e2e: wasm
	cd web && npx playwright test

build: wasm
	cd web && npm run build

# Deploy the web game to https://forfuckssake.today (wrangler.jsonc). Needs CLOUDFLARE_API_TOKEN: set by hand, or read
# from zeecrets (bundle for-fucks-sake-tools, shared layer) with the tenant key in ZAZZLE_TENANT_KEY and the zeecrets CLI;
# otherwise wrangler uses `wrangler login`. Normally the zizd pipeline deploys (every commit on main); this is the by-hand path.
deploy: wasm
	cd web && FFS_VERSION="$$(git describe --tags --always)" npm run build
	if [ -z "$${CLOUDFLARE_API_TOKEN:-}" ] && [ -n "$${ZAZZLE_TENANT_KEY:-}" ]; then \
	  CLOUDFLARE_API_TOKEN=$$(ZEECRETS_TOKEN=$$ZAZZLE_TENANT_KEY ZEECRETS_URL=$${ZEECRETS_URL:-https://zazzcat.com/apps/zeecrets} \
	    zeecrets get --bundle for-fucks-sake-tools --env production --format env | sed -n 's/^CLOUDFLARE_API_TOKEN=//p') && export CLOUDFLARE_API_TOKEN; \
	fi; npx --yes wrangler@4.156.0 deploy

test: wasm
	cargo fmt --check
	cargo clippy --all-targets -- -D warnings
	cargo test
	cd web && npm run typecheck && npm test
