class_name AttackGate
extends RefCounted
## Spaces out enemy attack starts so a whole wave can never strike in the same instant.
## An enemy asks before it begins an attack; if another enemy began one too recently,
## it waits and asks again next frame.

## Minimum time between two attack starts, across all enemies.
const GAP_MSEC: int = 220

static var _last_msec: int = -100000


## True (and claims the slot) when no other enemy has started an attack in the last GAP_MSEC.
static func try_claim() -> bool:
	var now := Time.get_ticks_msec()
	if now - _last_msec < GAP_MSEC:
		return false
	_last_msec = now
	return true


## Minimum time between two heavy (area) attacks: earthquakes and flame bursts.
const HEAVY_GAP_MSEC: int = 900

static var _last_heavy_msec: int = -100000


## Like try_claim(), but for the big area attacks, which are also kept apart from each
## other so the Hero never has to escape two of them at once.
static func try_claim_heavy() -> bool:
	var now := Time.get_ticks_msec()
	if now - _last_heavy_msec < HEAVY_GAP_MSEC or not try_claim():
		return false
	_last_heavy_msec = now
	return true
