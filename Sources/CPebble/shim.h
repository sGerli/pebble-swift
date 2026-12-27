#pragma once

// The installed SDK's header, with the app's resource IDs and message keys.
#include <pebble.h>

// What Swift cannot import from C: defines that the build passes to the compiler.

enum {
  pebble_swift_screen_width = PBL_DISPLAY_WIDTH,
  pebble_swift_screen_height = PBL_DISPLAY_HEIGHT,
};

// Variadic functions.

static inline void pebble_swift_log(uint8_t level, const char *file, int line,
                                    const char *message) {
  app_log(level, file, line, "%s", message);
}

static inline void pebble_swift_log_int(uint8_t level, const char *file, int line,
                                        const char *label, int value) {
  app_log(level, file, line, "%s %d", label, value);
}

static inline void pebble_swift_log_out_of_memory(size_t size) {
  app_log(APP_LOG_LEVEL_ERROR, "pebble-swift", 0, "out of memory (%d bytes)", (int)size);
}

// Swift does not import a tuple's value.

static inline const void *pebble_swift_tuple_data(const Tuple *tuple) {
  return tuple->value->data;
}

/// NULL if it is not text, or has no zero at its end: reading it would go on into
/// what comes after it.
static inline const char *pebble_swift_tuple_string(const Tuple *tuple) {
  if (!tuple || tuple->type != TUPLE_CSTRING || !tuple->length) return NULL;
  return tuple->value->data[tuple->length - 1] == 0 ? tuple->value->cstring : NULL;
}

/// Returns false if it is not a number.
static inline bool pebble_swift_tuple_int(const Tuple *tuple, int32_t *result) {
  if (!tuple || (tuple->type != TUPLE_INT && tuple->type != TUPLE_UINT)) return false;
  const bool is_signed = tuple->type == TUPLE_INT;
  switch (tuple->length) {
    case 1: *result = is_signed ? tuple->value->int8 : tuple->value->uint8; return true;
    case 2: *result = is_signed ? tuple->value->int16 : tuple->value->uint16; return true;
    case 4: *result = tuple->value->int32; return true;
    default: return false;
  }
}
