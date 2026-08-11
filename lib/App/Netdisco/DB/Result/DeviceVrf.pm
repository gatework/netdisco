use utf8;
package App::Netdisco::DB::Result::DeviceVrf;

use strict;
use warnings;

use base 'App::Netdisco::DB::Result';

__PACKAGE__->table('device_vrf');
__PACKAGE__->add_columns(
  'ip',          { data_type => 'inet', is_nullable => 0 },
  'vrf',         { data_type => 'text', is_nullable => 0, default_value => 'default' },
  'rd',          { data_type => 'text', is_nullable => 1 },
  'description', { data_type => 'text', is_nullable => 1 },
  'is_default',  { data_type => 'boolean', is_nullable => 0, default_value => \"false" },
  'last_seen',   { data_type => 'timestamp', is_nullable => 0, default_value => \"LOCALTIMESTAMP" },
);

__PACKAGE__->set_primary_key('ip', 'vrf');

__PACKAGE__->belongs_to(
  device => 'App::Netdisco::DB::Result::Device',
  'ip',
  { on_delete => 'CASCADE', on_update => 'CASCADE' },
);

1;
