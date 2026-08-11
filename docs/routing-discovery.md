# Routing protocol discovery and global RIB design

## Goal

Extend Netdisco routed-neighbor discovery into a VRF-aware routing inventory that can answer:

- Which devices participate in BGP, OSPF, or IS-IS?
- Which protocol neighbor caused a device to be discovered?
- Which prefixes exist in each device/VRF RIB?
- What is the next hop, outgoing interface, route source, metric, and age?
- For a destination prefix/address, what does the network-wide routing view look like?

The implementation should preserve the current discovery model. Netdisco already discovers routed peers in `Discover/NextHopNeighbors.pm`; this feature enriches and persists that information rather than replacing it.

## Architecture boundary

Route-table MIB access belongs in `SNMP::Info`, not directly in Netdisco.

`SNMP::Info::Layer3` should expose normalized accessors for the standard IP-FORWARD-MIB tables:

- `inetCidrRouteTable` (preferred, IPv4/IPv6)
- `ipCidrRouteTable` (IPv4 compatibility fallback)

Netdisco should only consume normalized route records. Vendor-specific Cisco/H3C workarounds should live in the appropriate SNMP::Info Layer3 subclass.

## Data model

### device_route

One row represents one selected/installed RIB entry observed on one device in one routing context.

Suggested columns:

- `ip inet NOT NULL` - Netdisco device management IP
- `vrf text NOT NULL DEFAULT 'default'`
- `destination inet NOT NULL`
- `prefixlen integer NOT NULL`
- `next_hop inet`
- `ifindex bigint`
- `route_type text` - local, remote, reject, blackhole, other
- `protocol text` - connected/local/static/ospf/isis/bgp/rip/other
- `metric bigint`
- `admin_distance integer`
- `age integer`
- `next_hop_as bigint`
- `route_source text NOT NULL DEFAULT 'snmp'`
- `last_seen timestamp NOT NULL DEFAULT LOCALTIMESTAMP`

Primary key should allow ECMP. Recommended key:

`(ip, vrf, destination, prefixlen, next_hop, ifindex, protocol)`

Indexes:

- `(vrf, destination, prefixlen)`
- GiST/SP-GiST on a derived `cidr`/`inet` prefix column if longest-prefix-match queries become hot
- `(ip, vrf)`
- `(protocol)`

### device_routing_peer

Persist protocol adjacency separately from RIB entries.

Suggested columns:

- `ip inet NOT NULL`
- `vrf text NOT NULL DEFAULT 'default'`
- `protocol text NOT NULL` - bgp/ospf/isis
- `peer_ip inet NOT NULL`
- `peer_router_id inet`
- `peer_as bigint`
- `state text`
- `local_ip inet`
- `ifindex bigint`
- `last_seen timestamp NOT NULL DEFAULT LOCALTIMESTAMP`

Primary key: `(ip, vrf, protocol, peer_ip)`.

This avoids deriving topology from the RIB and makes protocol-neighbor troubleshooting straightforward.

### device_vrf

VRF should be first-class rather than encoded into route strings.

Suggested columns:

- `ip inet NOT NULL`
- `vrf text NOT NULL`
- `rd text`
- `description text`
- `is_default boolean NOT NULL DEFAULT false`
- `last_seen timestamp NOT NULL DEFAULT LOCALTIMESTAMP`

Primary key: `(ip, vrf)`.

## Discovery flow

1. Normal Netdisco device discovery establishes SNMP connectivity and device class.
2. Existing `NextHopNeighbors` reads OSPF/IS-IS/BGP peers.
3. A new `Discover::Routing` plugin reads normalized protocol peers and the RIB.
4. Store phase upserts `device_vrf`, `device_routing_peer`, and `device_route` in a transaction.
5. Rows not seen in the current successful poll for that device/VRF are deleted or expired.
6. Peer IPs and selected RIB next hops may be fed back into the discovery queue when policy permits.

Do not blindly discover every route next hop. Only enqueue a next hop when all of the following are true:

- address is valid and not loopback/link-local/multicast
- it is not already known
- it passes Netdisco discover ACLs
- the route is active/usable
- protocol is one of the configured routed discovery protocols

Protocol adjacency remains the highest-confidence discovery source; RIB next-hop discovery is a fallback/enrichment source.

## VRF handling

SNMPv3 contexts and community-indexing are device-specific. The Netdisco layer should model this as a list of routing contexts and ask the transport for a reader scoped to a context.

Desired transport contract:

```perl
my @contexts = $snmp->routing_contexts; # default plus discovered VRFs
my $vrf_snmp = App::Netdisco::Transport::SNMP->reader_for_context($device, $context);
```

For the default/global table, context is `default`.

Cisco implementations may require SNMP contexts or community indexing depending on platform and configuration. H3C/Comware may expose VPN-instance routing data through vendor MIBs or SNMP context configuration. Those differences belong in SNMP::Info/transport adapters.

VRF failure must not fail the whole device discovery. Each context is independently best-effort with a clear status message.

## Route normalization

Normalize protocol values into a small stable vocabulary:

- `connected`
- `local`
- `static`
- `ospf`
- `isis`
- `bgp`
- `rip`
- `other`

Preserve raw protocol/type values in debug logs if normalization is lossy.

For IPv4/IPv6 route rows, normalize destination to canonical network address plus prefix length before storage.

Do not treat the distributed Netdisco database as a single authoritative forwarding table. It is a time-stamped observation of many device RIBs. A network-wide query should therefore return provenance (`device`, `vrf`, `last_seen`, `protocol`) and never collapse conflicting entries without showing their sources.

## Network-wide route query

The useful abstraction is a global route *view*, not a synthetic merged FIB.

For an IP lookup:

1. Filter routes where the stored prefix contains the target address.
2. Partition by `(device, vrf)`.
3. Pick the longest prefix per partition.
4. Return device, VRF, prefix, next hop(s), protocol, metric, and last_seen.

For a prefix lookup, additionally show all devices advertising/learning the exact prefix.

Future path-trace can recursively follow next hops while retaining `(device, vrf)` state and detecting loops.

## Cisco and H3C support strategy

### Cisco

Start with standard MIBs:

- BGP4-MIB for classic BGP peer information
- OSPF-MIB for OSPFv2 peers
- ISIS-MIB for IS-IS adjacency
- IP-FORWARD-MIB for RIB

Where modern IOS-XE/NX-OS/IOS-XR data is not represented by the classic MIB, add vendor-specific SNMP::Info subclass overrides rather than branching in Netdisco.

### H3C / Comware

`SNMP::Info::Layer3::H3C` already inherits generic Layer3 BGP/OSPF/IS-IS behavior. Keep standard MIBs as the first path. Add HH3C vendor MIB overrides only where captured device walks prove the standard table absent or incomplete.

## Configuration

Suggested settings:

```yaml
discover_routing: true
discover_routing_peers: true
discover_route_next_hops: false
routing_protocols: [bgp, ospf, isis]
routing_collect_rib: true
routing_collect_vrfs: true
routing_max_routes_per_vrf: 500000
routing_stale_after: 2h
```

`discover_route_next_hops` should default to false because a large provider/enterprise RIB can contain next hops that are not management targets.

## Scale and trust

A full Internet BGP table on multiple routers can create millions of rows. Therefore:

- stream/batch inserts, do not keep the entire RIB in Perl memory
- use per-device/per-VRF transactions
- enforce a configurable route cap
- record poll completion before deleting stale rows
- retain `last_seen` and device provenance
- optionally support `routing_prefix_include`/`routing_prefix_exclude` ACLs

The global route view is trustworthy only to the extent that collection timestamps and device reachability are visible. Queries should surface stale data explicitly.

## Recommended implementation order

1. Add normalized `inetCidrRouteTable`/`ipCidrRouteTable` accessors in `snmp-info`.
2. Add Netdisco schema/results for VRFs, routing peers, and routes.
3. Add default-VRF route collection.
4. Persist protocol peer state and improve routed discovery diagnostics.
5. Add VRF context enumeration/readers for Cisco and H3C.
6. Add route lookup UI/API.
7. Add optional route-next-hop discovery and path trace.

This sequence gives a useful default-VRF global route inventory before taking on platform-specific VRF context mechanics.
