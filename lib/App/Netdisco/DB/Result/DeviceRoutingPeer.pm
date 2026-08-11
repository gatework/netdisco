use utf8;
package App::Netdisco::DB::Result::DeviceRoutingPeer;

use strict;
use warnings;

use base 'App::Netdisco::DB::Result';

__PACKAGE__->table('device_routing_peer');
__PACKAGE__->add_columns(
  'ip',             { data_type => 'inet', is_nullable => 0 },
  'vrf',            { data_type => 'text', is_nullable => 0, default_value => 'default' },
  'protocol',       { data_type => 'text', is_nullable => 0 },
  'peer_ip',        { data_type => 'inet', is_nullable => 0 },
  'peer_router_id', { data_type => 'inet', is_nullable => 1 },
  'peer_as',        { data_type => 'bigint', is_nullable => 1 },
  'state',          { data_type => 'text', is_nullable => 1 },
  'local_ip',       { data_type => 'inet', is_nullable => 1 },
  'ifindex',        { data_type => 'bigint', is_nullable => 1 },
  'last_seen',      { data_type => 'timestamp', is_nullable => 0, default_value => \"LOCALTIMESTAMP" },
);

__PACKAGE__->set_primary_key('ip', 'vrf', 'protocol', 'peer_ip');

__PACKAGE__->belongs_to(
  device => 'App::Netdisco::DB::Result::Device',
  'ip',
  { on_delete => 'CASCADE', on_update => 'CASCADE' },
);

1;
