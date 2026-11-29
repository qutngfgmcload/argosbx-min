#!/usr/bin/env perl
use strict;
use warnings;
use Socket;

$| = 1;

my $PORT = $ENV{NAT_PORT} || die "[nat] NAT_PORT missing\n";
my $UP_PORT = $ENV{NAT_UP_PORT} || die "[nat] NAT_UP_PORT missing\n";
my $UP_IP = "127.0.0.1";
my @STUN = grep { length } split /\s*,\s*/, ($ENV{NAT_STUN} || "");
my $LINKS = $ENV{NAT_LINKS} || "";
my $URI = $ENV{NAT_URI} || "";
my $REPORT = $ENV{NAT_REPORT} || "";
my $TOKEN_FILE = $ENV{NAT_TOKEN_FILE} || "";
my $REPORT_SCRIPT = $ENV{NAT_REPORT_SCRIPT} || "";
my $CA_BUNDLE = $ENV{NAT_CA_BUNDLE} || "";
my $INTERVAL = 20;
my $IDLE = 180;

sub ts {
  my @t = gmtime(time);
  return sprintf("%04d-%02d-%02dT%02d:%02d:%02dZ", $t[5] + 1900, $t[4] + 1, $t[3], $t[2], $t[1], $t[0]);
}
sub logm { print STDOUT "[nat] ", ts(), " @_\n"; }

socket(my $main, PF_INET, SOCK_DGRAM, 17) or die "[nat] socket: $!\n";
bind($main, sockaddr_in($PORT, INADDR_ANY)) or die "[nat] bind udp/$PORT: $!\n";
logm "relay udp/$PORT -> $UP_IP:$UP_PORT";

sub stun_servers {
  my @out;
  for my $s (@STUN) {
    my ($h, $p) = $s =~ /^([A-Za-z0-9.-]+)(?::(\d+))?$/ or next;
    my $ip = inet_aton($h) or next;
    push @out, [$ip, $p || 3478];
  }
  return @out;
}
sub stun_send {
  my $pkt = "\x00\x01\x00\x00\x21\x12\xa4\x42\x11\x22\x33\x44\x55\x66\x77\x88\x99\xaa\xbb\xcc";
  for my $srv (stun_servers()) { send($main, $pkt, 0, sockaddr_in($srv->[1], $srv->[0])); }
}
sub stun_parse {
  my ($b) = @_;
  return undef unless defined $b && length($b) >= 20 && substr($b, 4, 4) eq "\x21\x12\xa4\x42";
  my $pos = 20;
  while ($pos + 4 <= length($b)) {
    my ($t, $l) = unpack("nn", substr($b, $pos, 4));
    last if $pos + 4 + $l > length($b);
    if ($t == 0x0020 || $t == 0x0001) {
      my $v = substr($b, $pos + 4, $l);
      next unless length($v) >= 7;
      my ($p, $i) = unpack("xnN", $v);
      if ($t == 0x0020) { $p ^= 0x2112; $i ^= 0x2112A442; }
      return inet_ntoa(pack("N", $i)) . ":" . $p;
    }
    $pos += 4 + (($l + 3) & ~3);
  }
  return undef;
}
sub write_link {
  my ($uri) = @_;
  return unless length($LINKS) && length($uri);
  my @keep;
  if (open(my $fh, "<", $LINKS)) { @keep = grep { !/^hysteria2:\/\// } <$fh>; close $fh; }
  if (open(my $out, ">", $LINKS)) { print {$out} @keep, "$uri\n"; close $out; }
}
sub json_quote {
  my ($value) = @_;
  $value =~ s/\\/\\\\/g;
  $value =~ s/"/\\"/g;
  $value =~ s/\n/\\n/g;
  $value =~ s/\r/\\r/g;
  return '"' . $value . '"';
}
sub report {
  my ($addr) = @_;
  my ($ip, $p) = $addr =~ /^(\d+\.\d+\.\d+\.\d+):(\d+)$/ or return;
  my $uri = $URI;
  $uri =~ s/%s/$addr/g;
  logm "public mapping is now $addr";
  write_link($uri);
  return unless length($REPORT) && length($TOKEN_FILE) && length($REPORT_SCRIPT);

  my $payload = '{"ip":' . json_quote($ip)
    . ',"port":' . json_quote($p)
    . ',"uri":' . json_quote($uri)
    . ',"time":' . json_quote(ts()) . '}';
  my $ok = 0;
  {
    local $ENV{SIGNAL_URL} = $REPORT;
    local $ENV{SIGNAL_TOKEN_FILE} = $TOKEN_FILE;
    local $ENV{SIGNAL_CA_BUNDLE} = $CA_BUNDLE;
    if (open(my $pipe, "|-", $REPORT_SCRIPT)) {
      print {$pipe} $payload;
      $ok = close($pipe) ? 1 : 0;
    }
  }
  logm($ok ? "reported to signaling server" : "report to signaling server FAILED");
}

$SIG{PIPE} = "IGNORE";
my %flows;
my %stun_peer;
$stun_peer{inet_ntoa($_->[0]) . ":" . $_->[1]} = 1 for stun_servers();
my $mapped = "";
my $pending = "";
my $last_probe = 0;
stun_send();
$last_probe = time;

while (1) {
  my $rin = "";
  vec($rin, fileno($main), 1) = 1;
  for my $ca (keys %flows) { vec($rin, fileno($flows{$ca}{fh}), 1) = 1; }
  my $timeout = $last_probe + $INTERVAL - time;
  $timeout = 0.5 if $timeout <= 0;
  my $n = select(my $rout = $rin, undef, undef, $timeout);
  if (time - $last_probe >= $INTERVAL) { stun_send(); $last_probe = time; }
  if (!$n) {
    for my $ca (keys %flows) {
      if (time - $flows{$ca}{at} > $IDLE) {
        my $fh = delete $flows{$ca}{fh};
        close $fh if $fh;
        delete $flows{$ca};
      }
    }
    next;
  }
  if (vec($rout, fileno($main), 1)) {
    my $from = recv($main, my $buf, 65535, 0);
    next unless defined $from;
    my ($cp, $ci) = sockaddr_in($from);
    my $peer = inet_ntoa($ci) . ":" . $cp;
    my $mapped_addr = stun_parse($buf);
    if (defined $mapped_addr && $stun_peer{$peer}) {
      if ($mapped_addr ne $mapped) {
        if ($mapped_addr eq $pending || $mapped eq "") { $mapped = $mapped_addr; report($mapped_addr); }
        else { $pending = $mapped_addr; }
      }
      next;
    }
    next if $cp == $UP_PORT;
    my $ca = inet_ntoa($ci) . ":" . $cp;
    my $flow = $flows{$ca};
    unless ($flow) {
      socket(my $tmp, PF_INET, SOCK_DGRAM, 17) or next;
      $flow = { fh => $tmp, ip => $ci, port => $cp, at => time };
      $flows{$ca} = $flow;
      logm "new flow from $ca";
    }
    $flow->{at} = time;
    send($flow->{fh}, $buf, 0, sockaddr_in($UP_PORT, inet_aton($UP_IP)));
  }
  for my $ca (keys %flows) {
    my $flow = $flows{$ca};
    next unless vec($rout, fileno($flow->{fh}), 1);
    my $from = recv($flow->{fh}, my $buf, 65535, 0);
    next unless defined $buf && length $buf;
    $flow->{at} = time;
    send($main, $buf, 0, sockaddr_in($flow->{port}, $flow->{ip}));
  }
}
