package com.wasalli.security;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;

import com.wasalli.config.WasalliProperties;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.web.cors.CorsConfiguration;

class SecurityConfigCorsTest {
    @Test
    void allowsLocalFrontendOriginsOnAnyPortButRejectsUnlistedHosts() {
        var properties = new WasalliProperties(
                new WasalliProperties.Jwt("0123456789abcdef0123456789abcdef", 720),
                "Africa/Tunis",
                new WasalliProperties.Admin("admin@example.com", ""),
                new WasalliProperties.Loyalty(1),
                false,
                new WasalliProperties.Cors(
                        List.of("http://localhost:4200"),
                        List.of("http://localhost:[*]", "http://127.0.0.1:[*]")),
                new WasalliProperties.SocialAuth("", "", ""));
        var source = new SecurityConfig().corsConfigurationSource(properties);
        CorsConfiguration cors = source.getCorsConfiguration(new MockHttpServletRequest("OPTIONS", "/api/auth/login"));

        assertThat(cors).isNotNull();
        assertThat(cors.checkOrigin("http://localhost:65173")).isEqualTo("http://localhost:65173");
        assertThat(cors.checkOrigin("http://127.0.0.1:54321")).isEqualTo("http://127.0.0.1:54321");
        assertThat(cors.checkOrigin("https://example.com")).isNull();
    }
}
