use utf8;
package App::Netdisco::DB::Result::DeviceRoute;

use strict;
use warnings;

use base 'App::Netdisco::DB::Result';

__PACKAGE__->table('device_route');
__PACKAGE__->add_columns(
  'ip',             { data_type => 'inet', is_nullable => 0 },
  'vrf',            { data_type => 'text', is_nullable => 0, default_value => 'default' },
  'destination',    { data_type => 'inet', is_nullable => 0 },
  'prefixlen',      { data_type => 'integer', is_nullable => 0 },
  'next_hop',       { data_type => 'inet', is_nullable => 1 },
  'ifindex',        { data_type => 'bigint', is_nullable => 1 },
  'route_type',     { data_type => 'text', is_nullable => 1 },
  'protocol',       { data_type => 'text', is_nullable => 0, default_value => 'other' },
  'metric',         { data_type => 'bigint', is_nullable => 1 },
  'admin_distance', { data_type => 'integer', is_nullable => 1 },
  'age',            { data_type => 'integer', is_nullable => 1 },
  'next_hop_as',    { data_type => 'bigint', is_nullable => 1 },
  'route_source',   { data_type => 'text', is_nullable => 0, default_value => 'snmp' },
  'last_seen',      { data_type => 'timestamp', is_nullable => 0, default_value => \"LOCALTIMESTAMP" },
);

__PACKAGE__->belongs_to(
  device => 'App::Netdisco::DB::Result::Device',
  'ip',
  { on_delete => 'CASCADE', on_update => 'CASCADE' },
);

1;
