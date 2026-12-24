#pragma once

// The installed SDK's header, with the app's resource IDs and message keys.
#include <pebble.h>

// What Swift cannot import from C: variadic functions and #ifdef.

static inline void pebble_swift_log(uint8_t level, const char *file, int line,
                                    const char *message) {
  app_log(level, file, line, "%s", message);
}

static inline void pebble_swift_log_out_of_memory(size_t size) {
  app_log(APP_LOG_LEVEL_ERROR, "pebble-swift", 0, "out of memory (%d bytes)", (int)size);
}
