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
