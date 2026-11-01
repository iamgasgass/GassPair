// Jackson Coxson
// Bindings to idevice - https://github.com/jkcoxson/idevice
//
// Subset of idevice's C header (as shipped by StikDebug) with exactly the
// declarations used by the "Pair iPhone or iPad" / "Pair Apple TV" flows.
// The implementations come from the `idevice-ffi` crate linked into
// libgasspair_ffi.a (same idevice revision as the rest of GassPair).

#ifdef _WIN32
  #ifndef WIN32_LEAN_AND_MEAN
  #define WIN32_LEAN_AND_MEAN
  #endif
  #include <winsock2.h>
  #include <ws2tcpip.h>
  typedef int                idevice_socklen_t;
  typedef struct sockaddr    idevice_sockaddr;
#else
  #include <sys/types.h>
  #include <sys/socket.h>
  typedef socklen_t          idevice_socklen_t;
  typedef struct sockaddr    idevice_sockaddr;
#endif


#ifndef IDEVICE_H
#define IDEVICE_H

#include <stdarg.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>

typedef struct PairableHostHandle PairableHostHandle;

typedef struct RpPairingFileHandle RpPairingFileHandle;

typedef struct IdeviceFfiError {
  int32_t code;
  int32_t sub_code;
  const char *message;
} IdeviceFfiError;

/**
 * The peer device identity learned during a successful pair-setup.
 *
 * Free with `rppairing_peer_device_free`.
 */
typedef struct RpPairingPeerDeviceC {
  /**
   * Peer identifier, the same identifier a later `verifyManualPairing` returns.
   */
  char *account_id;
  /**
   * The device's 16-byte `altIRK`, used to match its mDNS `authTag` records.
   */
  uint8_t alt_irk[16];
  /**
   * Hardware model identifier, e.g. "AppleTV14,1".
   */
  char *model;
  /**
   * User-visible device name, e.g. "Living Room".
   */
  char *name;
  /**
   * The device's UDID.
   */
  char *udid;
} RpPairingPeerDeviceC;

/**
 * Called when the device issues a setup PIN, so the caller can surface it to the
 * user. May be NULL.
 */
typedef void (*PairableHostPinCb)(const char *pin, void *context);

#ifdef __cplusplus
extern "C" {
#endif // __cplusplus

/**
 * Frees a string allocated by this library
 *
 * # Arguments
 * * [`string`] - The string to free
 *
 * # Safety
 * `string` must be a valid pointer to a string that was allocated by this library,
 * or NULL (in which case this function does nothing)
 */
void idevice_string_free(char *string);

/**
 * Frees data allocated by this library
 *
 * # Arguments
 * * [`data`] - The data to free
 *
 * # Safety
 * `data` must be a valid pointer to data that was allocated by this library,
 * or NULL (in which case this function does nothing)
 */
void idevice_data_free(uint8_t *data, uintptr_t len);

/**
 * Frees the IdeviceFfiError
 *
 * # Safety
 * `err` must be a struct allocated by this library
 */
void idevice_error_free(struct IdeviceFfiError *err);

struct IdeviceFfiError *pairable_host_prepare(const char *name,
                                              const char *model,
                                              bool allows_pinless_pairing,
                                              struct PairableHostHandle **out_handle,
                                              char **out_service_id,
                                              uint8_t **out_txt_data,
                                              uintptr_t *out_txt_len,
                                              uint8_t *out_host_alt_irk);

struct IdeviceFfiError *pairable_host_accept_fd(struct PairableHostHandle *handle,
                                                int32_t fd,
                                                PairableHostPinCb pin_cb,
                                                void *ctx,
                                                struct RpPairingPeerDeviceC **out_peer_device,
                                                struct RpPairingFileHandle **out_pairing_file);

/**
 * Frees a `PairableHostHandle`.
 *
 * # Safety
 * `handle` must be a handle from `pairable_host_prepare`/`pairable_host_new`, or NULL.
 */
void pairable_host_free(struct PairableHostHandle *handle);

struct IdeviceFfiError *rp_pairing_file_generate(const char *hostname,
                                                 struct RpPairingFileHandle **out);

/**
 * Writes an RPPairing file to a path.
 *
 * # Safety
 * `handle` and `path` must be valid.
 */
struct IdeviceFfiError *rp_pairing_file_write(struct RpPairingFileHandle *handle, const char *path);

/**
 * Frees an RPPairing file handle.
 *
 * # Safety
 * `handle` must be valid or NULL.
 */
void rp_pairing_file_free(struct RpPairingFileHandle *handle);

/**
 * Frees a peer device struct and its heap-allocated string fields.
 *
 * # Safety
 * `peer_device` must be a pointer returned by `rppairing_pair_network` or
 * `pairable_host_accept`, or NULL.
 */
void rppairing_peer_device_free(struct RpPairingPeerDeviceC *peer_device);

struct IdeviceFfiError *rppairing_pair_network(const idevice_sockaddr *addr,
                                               idevice_socklen_t addr_len,
                                               const char *hostname,
                                               struct RpPairingFileHandle *pairing_file,
                                               const char *(*pin_callback)(void *context),
                                               void *pin_context,
                                               struct RpPairingPeerDeviceC **out_peer_device);

#ifdef __cplusplus
}  // extern "C"
#endif  // __cplusplus

#endif  /* IDEVICE_H */
