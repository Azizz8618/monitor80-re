#!/usr/bin/env perl
# Build a page-padded Dubna-format overlay binary through tools/overlay.pl,
# besmtool, ovl2bin and ov2page.  No overlay conversion logic is duplicated.
use utf8;
use strict;
use warnings;
use feature 'unicode_strings';
use open ':encoding(UTF-8)';
use open ':std', ':encoding(UTF-8)';

use Cwd qw(getcwd);
use File::Spec;
use File::Temp qw(tempdir);
use FindBin;

my @overlay_opts;
while (1) {
    if ($#ARGV >= 0 && $ARGV[0] eq '-v') {
        push @overlay_opts, shift;
    }
    elsif ($#ARGV > 0 && $ARGV[0] eq '-o') {
        push @overlay_opts, shift, shift;
    }
    else {
        last;
    }
}

die "Usage: overlay-to-bin.pl [-v] [-o overlay-spec]... volume# rootmod output.bin page-count files\n"
    if $#ARGV < 4;

my $vol = shift @ARGV;
my $root = shift @ARGV;
my $output = shift @ARGV;
my $page_count = shift @ARGV;

die "volume# must be a number\n" if $vol !~ /^[0-9]+$/;
die "page-count must be a positive integer\n" if $page_count !~ /^[1-9][0-9]*$/;
die "No output name\n" if $output eq '';

my $output_abs = File::Spec->rel2abs($output);
my @inputs = map { File::Spec->rel2abs($_) } @ARGV;
for my $input (@inputs) {
    die "Where did $input go?\n" if !-f $input;
}

my $here = $FindBin::Bin;
my $overlay_pl = File::Spec->catfile($here, 'overlay.pl');
my $ovl2bin = defined $ENV{OVL2BIN} ? $ENV{OVL2BIN} : File::Spec->catfile($here, 'ovl2bin');
my $ov2page = defined $ENV{OV2PAGE} ? $ENV{OV2PAGE} : 'ov2page';
my $besmtool = defined $ENV{BESMTOOL} ? $ENV{BESMTOOL} : 'besmtool';

sub run {
    my (@command) = @_;
    system(@command) == 0 or die "Command failed: $command[0]\n";
}

sub run_filter {
    my ($input, $output_file, $program, @args) = @_;

    my $pid = fork();
    die "Cannot fork\n" if !defined $pid;
    if ($pid == 0) {
        open(STDIN, '<', $input) or die "$input: $!\n";
        open(STDOUT, '>', $output_file) or die "$output_file: $!\n";
        exec($program, @args) or die "$program: $!\n";
    }

    waitpid($pid, 0);
    die "Command failed: $program\n" if $? != 0;
}

my $tmp = tempdir(CLEANUP => 1);
my $cwd = getcwd();
my $scratch_ovl = File::Spec->catfile($tmp, 'scratch.ovl');
my $scratch_raw = File::Spec->catfile($tmp, 'scratch.raw');

chdir($tmp) or die "$tmp: $!\n";
eval {
    run($overlay_pl, @overlay_opts, $vol, $root, @inputs);

    run(
        $besmtool, 'dump', $vol,
        '--start=1',
        '--length=' . $page_count,
        '--to-file=' . $scratch_ovl,
    );

    run_filter($scratch_ovl, $scratch_raw, $ovl2bin);
    run_filter($scratch_raw, $output_abs, $ov2page);
    1;
} or do {
    my $error = $@ || 'unknown error';
    chdir($cwd);
    die $error;
};
chdir($cwd) or die "$cwd: $!\n";

die "Output was not created: $output_abs\n" if !-s $output_abs;
