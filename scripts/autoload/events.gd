extends Node
## Global signal bus. Systems emit here instead of holding references to each other.

@warning_ignore_start("unused_signal")
signal match_state_changed(old_state: StringName, new_state: StringName)
signal player_registered(peer_id: int)
signal player_unregistered(peer_id: int)
signal trap_hit(trap: Node, fuzzy: Node)
## A Fuzzy made noise the Boss can notice (host side)
signal fuzzy_noise(fuzzy: Node, loudness: float)
signal boss_emote(emote: int)
@warning_ignore_restore("unused_signal")
