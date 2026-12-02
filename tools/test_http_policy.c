#include <assert.h>
#include <stddef.h>
#include "http_policy.h"

int main(void) {
    /* Same-origin / non-browser requests do not send Origin. */
    assert(wkal_origin_allowed(NULL));
    assert(wkal_origin_allowed(""));
    assert(wkal_origin_allowed("http://127.0.0.1:18181"));
    assert(!wkal_origin_allowed("https://manuals.playstation.net"));
    assert(!wkal_origin_allowed("https://example.com"));
    assert(!wkal_origin_allowed("http://127.0.0.1:18181.evil"));

    /* Actions require POST, an allowed origin, and the request marker. */
    assert(wkal_action_allowed("POST", NULL, "1"));
    assert(wkal_action_allowed("POST", "http://127.0.0.1:18181", "1"));
    assert(!wkal_action_allowed("GET", NULL, "1"));
    assert(!wkal_action_allowed("PUT", NULL, "1"));
    assert(!wkal_action_allowed("POST", "https://example.com", "1"));
    assert(!wkal_action_allowed("POST", NULL, NULL));
    assert(!wkal_action_allowed("POST", NULL, "0"));

    return 0;
}
