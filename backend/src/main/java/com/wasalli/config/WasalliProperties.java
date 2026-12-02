package com.wasalli.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

/** Propriétés applicatives (préfixe "wasalli"). */
@ConfigurationProperties(prefix = "wasalli")
public record WasalliProperties(Jwt jwt, String timezone, Admin admin, Loyalty loyalty, boolean seedDemoData, Cors cors, SocialAuth socialAuth) {
    public record Jwt(String secret, long expirationMinutes) {}
    public record Cors(java.util.List<String> allowedOrigins, java.util.List<String> allowedOriginPatterns) {}
    public record Admin(String email, String password) {}
    public record SocialAuth(String googleClientId, String facebookAppId, String facebookAppSecret) {}
    /** pointsPerDinar : 1 DT dépensé = 1 point (section 23). */
    public record Loyalty(int pointsPerDinar) {}
}
