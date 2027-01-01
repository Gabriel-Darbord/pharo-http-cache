#!/usr/bin/env bash
# Checks this checkout against other programs. docs/checks.md says what for.
#
#   checks/run.sh                        all checks, on Pharo 14
#   PHARO=130 checks/run.sh cache-tests  one of them, on Pharo 13
#
# The checks: cache-tests conversations kill memory designs
#
# It downloads the newest image and VM of that Pharo. To use others:
#
#   CHECK_IMAGE=some.image CHECK_VM=/path/to/pharo checks/run.sh
#
# The image is copied and not changed. CONVERSATIONS, KILLS and MEGABYTES are the sizes of
# the checks conversations, kill and memory; SEED begins the random numbers of the first.
#
# Needs curl, git, unzip and Node 24. Downloads are kept in ~/.cache/pharo-http-cache (or
# $CHECK_CACHE). Everything else is in a temporary directory, which is removed at the end
# with all processes. Every server listens on this machine only.
set -euo pipefail

CACHE_TESTS=9cb211325a46d6708a1531b13537b625d8f58f30
HTTP2=7cabe82d0617021131a99f7a25ff6ed81f1852d6

checks=${*:-cache-tests conversations kill memory designs}
pharo=${PHARO:-140}
conversations=${CONVERSATIONS:-20000}
kills=${KILLS:-200}
megabytes=${MEGABYTES:-1024}
seed=${SEED:-1}

here=$(cd "$(dirname "$0")" && pwd)
checkout=$(dirname "$here")
cache=${CHECK_CACHE:-$HOME/.cache/pharo-http-cache}
mkdir -p "$cache"
cache=$(cd "$cache" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/pharo-http-cache.XXXXXX")
work=$(cd "$work" && pwd)
pids=''

# --- Processes

stop() {
	status=$?
	trap - EXIT
	end_all
	if [ $status -eq 0 ]; then
		rm -rf "$work"
	else
		echo "Failed. The logs are in $work" >&2
	fi
	exit $status
}
trap stop EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# Asks a process to stop, and makes it after two seconds.
end() {
	kill "$1" 2>/dev/null || return 0
	for _ in $(seq 20); do
		kill -0 "$1" 2>/dev/null || break
		sleep 0.1
	done
	kill -KILL "$1" 2>/dev/null || true
	wait "$1" 2>/dev/null || true
}

end_all() {
	for pid in $pids; do end "$pid"; done
	pids=''
}

# Runs a command for at most so many seconds, and shows what it says: as an error when it fails.
within() {
	local seconds=$1 pid
	shift
	"$@" >"$work/command.log" 2>&1 &
	pid=$!
	pids="$pids $pid"
	for _ in $(seq $((seconds * 5))); do
		kill -0 "$pid" 2>/dev/null || break
		sleep 0.2
	done
	if kill -0 "$pid" 2>/dev/null; then
		cat "$work/command.log" >&2
		echo "Stopped after $seconds seconds: $*" >&2
		return 1
	fi
	if ! wait "$pid"; then
		cat "$work/command.log" >&2
		echo "Failed: $*" >&2
		return 1
	fi
	cat "$work/command.log"
}

# Waits until a log has a line, and shows the log when it does not come.
wait_for() {
	local log=$1 pattern=$2
	for _ in $(seq 300); do
		grep -q "$pattern" "$log" && return
		sleep 0.1
	done
	cat "$log" >&2
	echo "A server does not listen" >&2
	return 1
}

# --- What it needs

prepare_pharo() {
	mkdir "$work/image"
	if [ -n "${CHECK_IMAGE:-}" ]; then
		vm=${CHECK_VM:?CHECK_VM is the VM for CHECK_IMAGE}
		vm=$(cd "$(dirname "$vm")" && pwd)/$(basename "$vm")
		cp "$CHECK_IMAGE" "$work/image/pharo.image"
		cp "${CHECK_IMAGE%.image}.changes" "$work/image/pharo.changes"
		cp "$(dirname "$CHECK_IMAGE")"/*.sources "$work/image/"
	else
		curl -fsSL --retry 3 -o "$work/image.zip" "https://files.pharo.org/image/$pharo/latest-64.zip"
		curl -fsSL --retry 3 -o "$work/vm.zip" \
			"https://files.pharo.org/get-files/$pharo/pharo-vm-$(uname -s)-$(uname -m)-stable.zip"
		unzip -q "$work/image.zip" -d "$work/image"
		unzip -q "$work/vm.zip" -d "$work/vm"
		mv "$work"/image/*.image "$work/image/pharo.image"
		mv "$work"/image/*.changes "$work/image/pharo.changes"
		case $(uname -s) in
			Darwin) vm=$work/vm/Pharo.app/Contents/MacOS/Pharo ;;
			*) vm=$work/vm/pharo ;;
		esac
	fi
	image=$work/image/pharo.image
	within 300 "$vm" --headless "$image" eval --save "Metacello new
		baseline: 'HTTPCache';
		repository: 'tonel://$checkout/src';
		onConflictUseIncoming;
		load: 'checks'.
		SystemVersion current asString" >"$work/load.log" || {
		tail -60 "$work/load.log" >&2
		return 1
	}
	echo "Loaded into $(tail -1 "$work/load.log" | tr -d "'")"
}

# Runs an expression for at most so many seconds, and shows what it answers. An error in it
# is a failure.
pharo() {
	within "$1" "$vm" --headless "$image" eval "($2) asString trimBoth" | sed "s/^'//; s/'\$//"
}

# Installs the packages that the lock file of this folder names.
install_packages() {
	npm ci --ignore-scripts --no-audit --no-fund >"$work/npm.log" 2>&1 || { cat "$work/npm.log" >&2; return 1; }
}

# --- The checks

# The suite, its server and its client are those of http-tests/cache-tests. They speak
# through three proxies, one after the other. For the tests of interim answers it needs
# undici, which comes from the locked packages of the other check: it has no lock of its own.
check_cache-tests() {
	local tests=$cache/cache-tests-$CACHE_TESTS port=${PORT:-18400} kind
	if [ ! -d "$tests" ]; then
		git init -q "$work/cache-tests"
		git -C "$work/cache-tests" fetch -q --depth 1 https://github.com/http-tests/cache-tests "$CACHE_TESTS"
		git -C "$work/cache-tests" checkout -q FETCH_HEAD
		mkdir "$work/undici"
		cp "$here"/conversations/package*.json "$work/undici"
		(cd "$work/undici" && install_packages)
		mv "$work/undici/node_modules" "$work/cache-tests"
		mv "$work/cache-tests" "$tests"
	fi
	(cd "$tests" && exec env npm_config_protocol=http npm_config_port="$port" npm_config_pidfile="$work/origin.pid" \
		node test-engine/server/server.mjs) >"$work/origin.log" 2>&1 &
	pids="$pids $!"
	wait_for "$work/origin.log" 'Listening'
	for kind in off private shared; do
		"$vm" --headless "$image" eval "HTTPCacheCheckProxy
			serve: '$kind' origin: 'http://localhost:$port' folder: '$work/$kind' megabytes: 64" >"$work/proxy-$kind.log" 2>&1 &
		pids="$pids $!"
		wait_for "$work/proxy-$kind.log" '^listening '
	done
	# Without a cache, to see that the suite tells a cache from none.
	for kind in off private shared; do
		within 900 node "$here/cache-tests/run.mjs" "$tests" \
			"http://localhost:$(sed -n 's/^listening //p' "$work/proxy-$kind.log")" "${kind/off/shared}" "$work/$kind.json" >/dev/null
	done
	node "$here/cache-tests/report.mjs" "$tests" off "$work/off.json"
	node "$here/cache-tests/report.mjs" "$tests" private "$work/private.json"
	node "$here/cache-tests/report.mjs" "$tests" shared "$work/shared.json"
}

replay() {
	pharo 1800 "HTTPCacheConversations replay: '$1' asFileReference to: '$2' asFileReference" >/dev/null
}

# First the conversations that showed something once, then random ones, then the same with a
# fault in the cache: the comparison has to find wrong answers.
check_conversations() {
	local fault
	cp -R "$here/conversations" "$work/conversations"
	cd "$work/conversations"
	install_packages
	node peer.mjs kept.ndjson kept-peer.ndjson
	replay "$PWD/kept.ndjson" "$PWD/kept-ours.ndjson"
	echo "The kept ones:"
	node compare.mjs kept.ndjson kept-ours.ndjson kept-peer.ndjson | head -2
	node generate.mjs "$seed" "$conversations" >random.ndjson
	node peer.mjs random.ndjson peer.ndjson
	replay "$PWD/random.ndjson" "$PWD/ours.ndjson"
	echo "With the seed $seed:"
	node compare.mjs random.ndjson ours.ndjson peer.ndjson
	for fault in vary age renewal; do
		pharo 1800 "(HTTPCachePlantedFault named: '$fault') during: [
			HTTPCacheConversations replay: '$PWD/random.ndjson' asFileReference to: '$PWD/faulty.ndjson' asFileReference ]" >/dev/null
		if node compare.mjs random.ndjson faulty.ndjson peer.ndjson >faulty.log; then
			echo "The planted fault '$fault' was not found" >&2
			return 1
		fi
		echo "With the planted fault '$fault': $(sed -n 2p faulty.log)"
		grep -q '^wrong: ' faulty.log
	done
	cd "$work"
}

check_kill() {
	mkdir "$work/kill" "$work/damage"
	within 1800 node "$here/disk/kill.mjs" "$kills" "$work/kill" "$vm" "$image" --headless
	DAMAGE=1 within 900 node "$here/disk/kill.mjs" $((kills / 4)) "$work/damage" "$vm" "$image" --headless
}

check_memory() {
	local http2=$cache/http2-$HTTP2
	if [ ! -d "$http2" ]; then
		git init -q "$work/http2"
		git -C "$work/http2" fetch -q --depth 1 https://github.com/Gabriel-Darbord/pharo-http2 "$HTTP2"
		git -C "$work/http2" checkout -q FETCH_HEAD
		mv "$work/http2" "$http2"
	fi
	within 300 "$vm" --headless "$image" eval --save "Metacello new
		baseline: 'HTTP2';
		repository: 'tonel://$http2/src';
		load: 'client'. true" >"$work/http2.log" || { tail -60 "$work/http2.log" >&2; return 1; }
	mkdir "$work/memory"
	within 1800 node "$here/memory/large.mjs" "$megabytes" "$work/memory" "$vm" "$image" --headless
}

# Not a check but a comparison: docs/disk.md says what follows from it.
check_designs() {
	pharo 900 'HTTPCacheDiskDesigns report'
}

prepare_pharo
cd "$work" # Pharo writes PharoDebug.log where it is started.
for check in $checks; do
	echo
	echo "== $check"
	"check_$check"
	end_all
done
