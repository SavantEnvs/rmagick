// Leak detection off for every fuzz/standalone binary (SPEC §6.2 item 15). Ruby itself leaks at exit.
extern "C" int __lsan_is_turned_off() { return 1; }
