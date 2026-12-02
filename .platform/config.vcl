import vsthrottle;

sub vcl_recv {
    set req.backend_hint = drupal.backend();

    # Block IP addresses with an abuse score of 25 or more.
    # @see https://fixed.docs.upsun.com/development/headers.html#classification-data-headers
    # @see https://www.abuseipdb.com
    if ( std.integer(req.http.Client-Abuse-Score, 0) >= 25 ) {
        return (synth(403, "Forbidden"));
    }

    # Intercept known attack vector URLs before the main Drupal app. Include all
    # requests to the old CAHRS resource library facet filters (`f(\[|%5B)...`).
    if (req.url ~ "^/wp-"
        || req.url ~ "^/Documents\$"
        || req.url ~ "^/Managed\$"
        || req.url ~ "^/\.env"
        || req.url ~ "^/api/server/version"
        || req.url ~ "f(\[|%5B)\d(\]|%5D)="
        || req.url ~ "^/core/install.php"
    ) {
        return(synth(404));
    }

    # The Platform.sh router provides the real client IP as the `X-Client-IP`
    # header. This replaces client.identity in other implementations.
    # If a client has exceeded 10 page requests in 15 seconds, block them for
    # 60 seconds.
    # if (req.url !~ "^[^?]*\.(css|gif|ico|jpeg|jpg|js|pdf|png|svg|ttf|txt|webm|webp|woff|woff2|xml)(\?.*)?$" && vsthrottle.is_denied(req.http.X-Client-IP, 10, 15s, 60s)) {
    #     return (synth(429, "Too Many Requests"));
    # }

    # If a client has exceeded 3 CAHRS resource library requests in 10 seconds,
    # block them for 60 seconds.
    # if (req.url ~ "^/cahrs/research-and-insights/resource-library" && vsthrottle.is_denied(req.http.X-Client-IP, 3, 10s, 60s)) {
    #     return (synth(429, "Too Many Requests"));
    # }

    # Throttle all requests to the CAHRS resource library to 2 every second.
    if (req.url ~ "^/cahrs/research-and-insights/resource-library" && vsthrottle.is_denied("/cahrs/research-and-insights/resource-library", 2, 1s)) {
        return (synth(429, "Too Many Requests"));
    }

    # Throttle all requests to the CAHRS HRBP resource library to 2 every second.
    if (req.url ~ "hrbp-framework-resources$" && vsthrottle.is_denied("cahrs-hrbp-framework-resources", 2, 1s)) {
        return (synth(429, "Too Many Requests"));
    }

    # Bypass the cache. We'll enable it later, when we've configured the Purge module for Drupal.
    return (pass);
}

sub vcl_synth {
    if (resp.status == 403 && req.http.Client-Abuse-Score) {
        set resp.reason = "Forbidden - Abuse Score";
    }
}