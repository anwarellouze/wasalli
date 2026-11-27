package com.wasalli.service;

import java.net.URI;
import java.util.Locale;

import com.fasterxml.jackson.databind.JsonNode;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;
import org.springframework.web.client.RestClientResponseException;
import org.springframework.web.util.UriComponentsBuilder;

import com.wasalli.config.WasalliProperties;
import com.wasalli.domain.Enums.SocialProvider;
import com.wasalli.web.ApiException;

@Service
public class SocialIdentityVerifier {
    private final RestClient restClient;
    private final WasalliProperties.SocialAuth config;

    public SocialIdentityVerifier(
            @Qualifier("socialIdentityRestClient") RestClient restClient,
            WasalliProperties properties) {
        this.restClient = restClient;
        this.config = properties.socialAuth();
    }

    public VerifiedIdentity verify(SocialProvider provider, String credential) {
        if (provider == null || credential == null || credential.isBlank()) {
            throw ApiException.badRequest("Identifiants sociaux invalides");
        }
        return switch (provider) {
            case GOOGLE -> verifyGoogle(credential);
            case FACEBOOK -> verifyFacebook(credential);
        };
    }

    private VerifiedIdentity verifyGoogle(String idToken) {
        if (config == null || blank(config.googleClientId())) {
            throw unavailable("Google");
        }
        URI uri = UriComponentsBuilder.fromUriString("https://oauth2.googleapis.com/tokeninfo")
                .queryParam("id_token", idToken)
                .build()
                .encode()
                .toUri();
        JsonNode claims = get(uri, null);
        String issuer = text(claims, "iss");
        if (!config.googleClientId().equals(text(claims, "aud"))
                || !("accounts.google.com".equals(issuer) || "https://accounts.google.com".equals(issuer))
                || !truthy(claims.path("email_verified"))) {
            throw invalidCredentials();
        }
        return identity(SocialProvider.GOOGLE, text(claims, "sub"), text(claims, "email"),
                text(claims, "name"));
    }

    private VerifiedIdentity verifyFacebook(String userToken) {
        if (config == null || blank(config.facebookAppId()) || blank(config.facebookAppSecret())) {
            throw unavailable("Facebook");
        }
        String appToken = config.facebookAppId() + "|" + config.facebookAppSecret();
        URI debugUri = UriComponentsBuilder.fromUriString("https://graph.facebook.com/debug_token")
                .queryParam("input_token", userToken)
                .queryParam("access_token", appToken)
                .build()
                .encode()
                .toUri();
        JsonNode debug = get(debugUri, null).path("data");
        if (!debug.path("is_valid").asBoolean()
                || !config.facebookAppId().equals(text(debug, "app_id"))
                || !hasEmailPermission(debug.path("scopes"))) {
            throw invalidCredentials();
        }

        JsonNode profile = get(
                URI.create("https://graph.facebook.com/me?fields=id,name,email"),
                userToken);
        if (!text(debug, "user_id").equals(text(profile, "id"))) {
            throw invalidCredentials();
        }
        return identity(SocialProvider.FACEBOOK, text(profile, "id"), text(profile, "email"),
                text(profile, "name"));
    }

    private JsonNode get(URI uri, String bearerToken) {
        try {
            JsonNode response = restClient.get()
                    .uri(uri)
                    .headers(headers -> {
                        if (bearerToken != null) headers.setBearerAuth(bearerToken);
                    })
                    .retrieve()
                    .body(JsonNode.class);
            if (response == null || response.isNull()) throw invalidCredentials();
            return response;
        } catch (RestClientResponseException e) {
            if (e.getStatusCode().is4xxClientError()) throw invalidCredentials();
            throw unavailable("Le fournisseur d'identité");
        } catch (RestClientException e) {
            throw unavailable("Le fournisseur d'identité");
        }
    }

    private VerifiedIdentity identity(SocialProvider provider, String subject, String email, String name) {
        if (blank(subject) || blank(email) || !email.matches("^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$")) {
            throw invalidCredentials();
        }
        return new VerifiedIdentity(provider, subject, email.trim().toLowerCase(Locale.ROOT),
                name == null ? "" : name.trim());
    }

    private boolean hasEmailPermission(JsonNode scopes) {
        if (!scopes.isArray()) return false;
        for (JsonNode scope : scopes) {
            if ("email".equals(scope.asText())) return true;
        }
        return false;
    }

    private boolean truthy(JsonNode value) {
        return value.isBoolean() ? value.asBoolean() : "true".equalsIgnoreCase(value.asText());
    }

    private String text(JsonNode node, String field) {
        return node.path(field).asText("");
    }

    private boolean blank(String value) {
        return value == null || value.isBlank();
    }

    private ApiException invalidCredentials() {
        return new ApiException(HttpStatus.UNAUTHORIZED, "Identifiants sociaux invalides ou expirés.");
    }

    private ApiException unavailable(String provider) {
        return new ApiException(HttpStatus.SERVICE_UNAVAILABLE,
                "La vérification " + provider + " est indisponible ou non configurée.");
    }

    public record VerifiedIdentity(SocialProvider provider, String subject, String email, String fullName) {}
}
