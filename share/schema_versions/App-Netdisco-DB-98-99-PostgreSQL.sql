BEGIN;

CREATE TABLE device_vrf (
    ip inet NOT NULL REFERENCES device(ip) ON DELETE CASCADE ON UPDATE CASCADE,
    vrf text NOT NULL DEFAULT 'default',
    rd text,
    description text,
    is_default boolean NOT NULL DEFAULT false,
    last_seen timestamp NOT NULL DEFAULT LOCALTIMESTAMP,
    PRIMARY KEY (ip, vrf)
);

CREATE INDEX device_vrf_vrf_idx ON device_vrf (vrf);

CREATE TABLE device_routing_peer (
    ip inet NOT NULL REFERENCES device(ip) ON DELETE CASCADE ON UPDATE CASCADE,
    vrf text NOT NULL DEFAULT 'default',
    protocol text NOT NULL CHECK (protocol IN ('bgp', 'ospf', 'isis')),
    peer_ip inet NOT NULL,
    peer_router_id inet,
    peer_as bigint,
    state text,
    local_ip inet,
    ifindex bigint,
    last_seen timestamp NOT NULL DEFAULT LOCALTIMESTAMP,
    PRIMARY KEY (ip, vrf, protocol, peer_ip)
);

CREATE INDEX device_routing_peer_peer_idx ON device_routing_peer (peer_ip);
CREATE INDEX device_routing_peer_protocol_idx ON device_routing_peer (protocol);

CREATE TABLE device_route (
    ip inet NOT NULL REFERENCES device(ip) ON DELETE CASCADE ON UPDATE CASCADE,
    vrf text NOT NULL DEFAULT 'default',
    destination inet NOT NULL,
    prefixlen integer NOT NULL CHECK (prefixlen >= 0 AND prefixlen <= 128),
    next_hop inet,
    ifindex bigint,
    route_type text,
    protocol text NOT NULL DEFAULT 'other',
    metric bigint,
    admin_distance integer,
    age integer,
    next_hop_as bigint,
    route_source text NOT NULL DEFAULT 'snmp',
    last_seen timestamp NOT NULL DEFAULT LOCALTIMESTAMP
);

CREATE UNIQUE INDEX device_route_identity_idx ON device_route (
    ip,
    vrf,
    destination,
    prefixlen,
    COALESCE(next_hop, '0.0.0.0'::inet),
    COALESCE(ifindex, -1),
    protocol
);

CREATE INDEX device_route_device_vrf_idx ON device_route (ip, vrf);
CREATE INDEX device_route_prefix_idx ON device_route (destination, prefixlen);
CREATE INDEX device_route_protocol_idx ON device_route (protocol);
CREATE INDEX device_route_last_seen_idx ON device_route (last_seen);

COMMIT;
