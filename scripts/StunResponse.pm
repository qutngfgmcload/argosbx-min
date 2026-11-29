package StunResponse;
use strict;
use warnings;
use Socket qw(inet_ntoa);
use Exporter qw(import);

our @EXPORT_OK = qw(stun_parse);

sub stun_parse {
  my ($b) = @_;
  return undef unless defined $b && length($b) >= 20;
  my ($message_type, $message_length) = unpack("nn", substr($b, 0, 4));
  return undef unless $message_type == 0x0101;
  return undef unless $message_length % 4 == 0 && length($b) >= 20 + $message_length;
  return undef unless substr($b, 4, 4) eq "\x21\x12\xa4\x42";

  my $pos = 20;
  my $end = 20 + $message_length;
  while ($pos + 4 <= $end) {
    my ($type, $length) = unpack("nn", substr($b, $pos, 4));
    my $padded_length = ($length + 3) & ~3;
    return undef if $pos + 4 + $padded_length > $end;

    if ($type == 0x0020 || $type == 0x0001) {
      my $value = substr($b, $pos + 4, $length);
      return undef unless length($value) == 8;
      my ($reserved, $family, $port, $address) = unpack("CCnN", $value);
      return undef unless $reserved == 0 && $family == 1;
      if ($type == 0x0020) {
        $port ^= 0x2112;
        $address ^= 0x2112A442;
      }
      return inet_ntoa(pack("N", $address)) . ":" . $port;
    }

    $pos += 4 + $padded_length;
  }
  return undef;
}

1;
