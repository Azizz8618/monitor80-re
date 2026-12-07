#!/usr/bin/env perl
# Build an OVERLAY* scenario like tools/overlay.pl, but invoke a composed
# module instead of *CALL OCATALOG.  No standalone Dubna-format .bin is
# produced: OVERLAY* composes + loads in the same task; *CALL X runs X.
use utf8;
use feature 'unicode_strings';
use open ':encoding(UTF-8)';
use open ':std', ':encoding(UTF-8)';

$verbose = 0;
@over = ();
while (1) {
if ($#ARGV >= 0 && $ARGV[0] eq '-v') { $verbose = 1; shift @ARGV; }
elsif ($#ARGV > 0 && $ARGV[0] eq '-o') { push @over, $ARGV[1]; shift @ARGV; shift @ARGV; }
else { last; }
}
die "Usage: overlay-run.pl [-v] [-o overlay-spec]... volume# rootmod callname files\n"
    if $#ARGV < 3;

$vol = shift @ARGV;
$root = shift @ARGV;
$callname = shift @ARGV;
# Remaining @ARGV are punched object modules (.obj) and/or source lists,
# same as tools/overlay.pl.

# Ensure a scratch volume exists for disk 60.  Searched via BESM6_PATH,
# like dispak; create ~/.besm6/<vol> when no image is found.
if ($vol =~ /^\d+$/) {
    my @paths;
    if (defined $ENV{BESM6_PATH} && $ENV{BESM6_PATH} ne '') {
        @paths = split /:/, $ENV{BESM6_PATH};
    } else {
        @paths = (((defined $ENV{HOME}) ? $ENV{HOME} : '/tmp') . '/.besm6',
                  '/usr/local/share/besm6');
    }
    my $found = 0;
    for my $dir (@paths) {
        if (-e "$dir/$vol") { $found = 1; last; }
    }
    if (!$found && @paths) {
        my $dir = $paths[0];
        mkdir $dir if !-d $dir;
        if (open(CREATE, '>>', "$dir/$vol")) { close(CREATE); }
        else { die "Cannot create scratch volume $dir/$vol\n"; }
    }
}

$b6 = "temp-run.b6";
open(B, ">$b6") || die "Cannot open $b6 for writing\n";
print B qq/шифр 419999ЗС5^
ЛЕН 60($vol-WR)^
ЕЕВ1А3
*NAME
*call yesmemory
*MADLEN
/;
print B "*NO LIST\n" unless $verbose;

map {
open(F, $_) || die "Where did $_ go?\n";
while (<F>) {
	print B;
}
close (F);
} (@ARGV);

print B qq/
*libra:2,22
/;
print B qq/
*call overlay*
 anything($root)
/;
print B join '\n', @over if @over;
print B qq/
*end record
*call $callname
*END FILE
``````
ЕКОНЕЦ
/;
close(B);
system("dispak -l $b6");
