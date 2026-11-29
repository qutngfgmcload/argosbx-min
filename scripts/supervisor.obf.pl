#!/usr/bin/env perl
use strict;
use warnings;

my $cleanup_file = $ENV{SUPERVISOR_CLEANUP_FILE} || "";
my @pids = @ARGV;
my $stopping = 0;
$SIG{TERM} = $SIG{INT} = sub { $stopping = 1; kill 'TERM', @pids; };
$SIG{ALRM} = sub { kill 'KILL', @pids; };
my $rc = 0;

while (1) {
  my $pid = wait();
  last if $pid < 0;
  my $child_rc = $? >> 8;
  $rc = $child_rc if !$stopping && $child_rc && !$rc;
  kill 'TERM', @pids;
  alarm 5;
}
1 while wait() >= 0;
unlink $cleanup_file if length($cleanup_file) && -f $cleanup_file;
exit 0 if $stopping;
$rc = 1 unless $rc;
print STDERR "[error] a service process exited unexpectedly (rc=$rc)\n";
exit $rc;
