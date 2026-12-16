// libFuzzer harness that embeds Ruby, loads rmagick (lib/rmagick.rb + the instrumented RMagick2.so)
// and hands each input, as a binary Ruby String, to fuzz_one(s) defined by mayhem/fuzz/<FUZZ_SCRIPT>.rb.
// Ruby exceptions (rmagick's documented way of rejecting bad input) are caught by rb_protect and
// cleared; anything that is not a Ruby exception (ASan/UBSan report, SEGV, abort) is a finding.
#include <ruby.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifndef RMAGICK_SRC
#error "RMAGICK_SRC must be defined"
#endif
#ifndef FUZZ_SCRIPT
#error "FUZZ_SCRIPT must be defined"
#endif

static VALUE do_call(VALUE s) { return rb_funcall(rb_cObject, rb_intern("fuzz_one"), 1, s); }

// Ruby's VM installs its own handlers for these signals (e.g. SIGSEGV -> rb_bug, SIGINT -> Interrupt;
// its SIGALRM handler is replaced by libFuzzer's own once fuzzing starts).
// Put back whatever the sanitizer runtime / process had before Ruby started, so a crash in the fuzzed
// code is reported by ASan rather than swallowed into Ruby's bug report.
static const int kSignals[] = {SIGSEGV, SIGBUS, SIGFPE, SIGILL, SIGABRT, SIGINT, SIGTERM, SIGHUP, SIGQUIT, SIGUSR1, SIGUSR2};
#define NSIG_SAVED (sizeof(kSignals) / sizeof(kSignals[0]))

int LLVMFuzzerInitialize(int *argc, char ***argv) {
    (void)argc; (void)argv;
    struct sigaction saved[NSIG_SAVED];
    for (size_t i = 0; i < NSIG_SAVED; i++) sigaction(kSignals[i], NULL, &saved[i]);

    // Restrict ImageMagick to in-process coders, no delegates/shell-outs, small resource limits
    // (mayhem/im/policy.xml), one thread, so each input's result depends only on that input.
    setenv("MAGICK_CONFIGURE_PATH", RMAGICK_SRC "/mayhem/im", 1);
    setenv("MAGICK_THREAD_LIMIT", "1", 1);
    setenv("MAGICK_OCL_DEVICE", "OFF", 1);

    static char *args[] = {"ruby", "-e", "", NULL};
    int ac = 3; char **av = args;
    ruby_sysinit(&ac, &av);
    {
        RUBY_INIT_STACK;
        ruby_init();
        ruby_options(3, args);
    }
    int st = 0;
    rb_eval_string_protect(
        "$LOAD_PATH.unshift('" RMAGICK_SRC "/lib', '" RMAGICK_SRC "/mayhem/build-fuzz')\n"
        "require 'rmagick'\n"
        "load '" RMAGICK_SRC "/mayhem/fuzz/common.rb'\n"
        "load '" RMAGICK_SRC "/mayhem/fuzz/" FUZZ_SCRIPT ".rb'\n",
        &st);
    if (st) {
        rb_p(rb_errinfo());
        fprintf(stderr, "fuzz_rmagick: failed to load rmagick/" FUZZ_SCRIPT ".rb\n");
        abort();
    }
    for (size_t i = 0; i < NSIG_SAVED; i++) sigaction(kSignals[i], &saved[i], NULL);
    return 0;
}

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    int st = 0;
    rb_protect(do_call, rb_str_new((const char *)data, (long)size), &st);
    if (st) rb_set_errinfo(Qnil);
    return 0;
}
