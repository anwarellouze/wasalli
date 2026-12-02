package com.wasalli.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.requestTo;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withSuccess;

import java.util.List;

import com.wasalli.config.WasalliProperties;
import com.wasalli.domain.Enums.SocialProvider;
import com.wasalli.web.ApiException;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;

class SocialIdentityVerifierTest {
    @Test
    void acceptsGoogleTokenOnlyForConfiguredAudienceAndVerifiedEmail() {
        RestClient.Builder builder = RestClient.builder();
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        server.expect(requestTo("https://oauth2.googleapis.com/tokeninfo?id_token=id-token"))
                .andRespond(withSuccess("""
                        {
                          "aud": "wasalli-web-client",
                          "iss": "https://accounts.google.com",
                          "sub": "google-user-id",
                          "email": "client@example.com",
                          "email_verified": "true",
                          "name": "Client Wasalli"
                        }
                        """, MediaType.APPLICATION_JSON));
        var properties = new WasalliProperties(
                new WasalliProperties.Jwt("0123456789abcdef0123456789abcdef", 720),
                "Africa/Tunis",
                new WasalliProperties.Admin("admin@example.com", ""),
                new WasalliProperties.Loyalty(1),
                false,
                new WasalliProperties.Cors(List.of(), List.of()),
                new WasalliProperties.SocialAuth("wasalli-web-client", "", ""));
        var verifier = new SocialIdentityVerifier(builder.build(), properties);

        var identity = verifier.verify(SocialProvider.GOOGLE, "id-token");

        assertEquals("google-user-id", identity.subject());
        assertEquals("client@example.com", identity.email());
        assertEquals("Client Wasalli", identity.fullName());
        server.verify();
    }

    @Test
    void rejectsGoogleTokenForAnotherAudience() {
        RestClient.Builder builder = RestClient.builder();
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        server.expect(requestTo("https://oauth2.googleapis.com/tokeninfo?id_token=id-token"))
                .andRespond(withSuccess("""
                        {
                          "aud": "different-client",
                          "iss": "accounts.google.com",
                          "sub": "google-user-id",
                          "email": "client@example.com",
                          "email_verified": true
                        }
                        """, MediaType.APPLICATION_JSON));
        var properties = new WasalliProperties(
                new WasalliProperties.Jwt("0123456789abcdef0123456789abcdef", 720),
                "Africa/Tunis",
                new WasalliProperties.Admin("admin@example.com", ""),
                new WasalliProperties.Loyalty(1),
                false,
                new WasalliProperties.Cors(List.of(), List.of()),
                new WasalliProperties.SocialAuth("wasalli-web-client", "", ""));
        var verifier = new SocialIdentityVerifier(builder.build(), properties);

        ApiException error = assertThrows(
                ApiException.class, () -> verifier.verify(SocialProvider.GOOGLE, "id-token"));

        assertEquals(HttpStatus.UNAUTHORIZED, error.getStatus());
        server.verify();
    }
}
