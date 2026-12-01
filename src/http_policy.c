#include <string.h>

#include "http_policy.h"

/* The installer page is served by this same loopback server. The PC host
 * serves its setup page from the spoofed User's Guide origin, so keep that
 * one legacy cross-origin flow working without allowing every website.
 * Keep this port in sync with WKALI_PORT in include/wkali.h. */
#define WKAL_ORIGIN_LOCAL "http://127.0.0.1:18181"
#define WKAL_ORIGIN_USER_GUIDE "https://manuals.playstation.net"

/* Required on action routes. A cross-origin HTML form cannot set it, and a
 * cross-origin fetch that tries is stopped by the CORS preflight above. */
#define WKAL_ACTION_HEADER_VALUE "1"

int wkal_origin_allowed(const char *origin) {
    /* No Origin header: same-origin navigation or a non-browser client. */
    if (origin == NULL || origin[0] == '\0')
        return 1;
    return strcmp(origin, WKAL_ORIGIN_LOCAL) == 0 ||
           strcmp(origin, WKAL_ORIGIN_USER_GUIDE) == 0;
}

int wkal_action_allowed(const char *method, const char *origin,
                        const char *request_header) {
    if (method == NULL || strcmp(method, "POST") != 0)
        return 0;
    if (!wkal_origin_allowed(origin))
        return 0;
    return request_header != NULL &&
           strcmp(request_header, WKAL_ACTION_HEADER_VALUE) == 0;
}
