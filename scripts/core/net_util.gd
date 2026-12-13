class_name NetUtil
## Small helpers for host-owned networked entities.


## Adds a host-authority MultiplayerSynchronizer for `props` (e.g. [":net_pos"]).
static func add_host_sync(node: Node, props: Array, interval: float = 0.05, on_change: Array = []) -> MultiplayerSynchronizer:
	var cfg := SceneReplicationConfig.new()
	for p in props:
		cfg.add_property(NodePath(p))
	for p in on_change:
		cfg.add_property(NodePath(p))
		cfg.property_set_replication_mode(NodePath(p), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	sync.replication_interval = interval
	sync.delta_interval = interval
	node.add_child(sync)
	return sync


## Broadcast an RPC to everyone including us, or just call it offline.
static func broadcast(obj: Node, method: StringName, args: Array = []) -> void:
	if Net.is_online():
		obj.callv("rpc", [method] + args)
	else:
		obj.callv(method, args)
