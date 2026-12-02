package com.wasalli.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.util.Optional;

import com.wasalli.domain.Enums.Role;
import com.wasalli.domain.Enums.SocialProvider;
import com.wasalli.domain.User;
import com.wasalli.repo.LoyaltyAccountRepository;
import com.wasalli.repo.PasswordResetCodeRepository;
import com.wasalli.repo.SocialIdentityRepository;
import com.wasalli.repo.UserRepository;
import com.wasalli.security.JwtService;
import com.wasalli.config.WasalliProperties;
import com.wasalli.web.ApiException;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;

@ExtendWith(MockitoExtension.class)
class AuthServiceSocialLoginTest {
    @Mock private UserRepository users;
    @Mock private SocialIdentityRepository socialIdentities;
    @Mock private LoyaltyAccountRepository loyalty;
    @Mock private PasswordResetCodeRepository resetCodes;
    @Mock private PasswordEncoder encoder;
    @Mock private JwtService jwt;
    @Mock private WasalliProperties props;

    private AuthService auth;

    @BeforeEach
    void setUp() {
        auth = new AuthService(users, socialIdentities, loyalty, resetCodes, encoder, jwt, props);
    }

    @Test
    void socialLoginCreatesClientAndStoresProviderIdentity() {
        var identity = new SocialIdentityVerifier.VerifiedIdentity(
                SocialProvider.GOOGLE, "google-subject", "client@example.com", "Client Wasalli");
        when(socialIdentities.findByProviderAndSubject(identity.provider(), identity.subject()))
                .thenReturn(Optional.empty());
        when(users.findByEmailIgnoreCase(identity.email())).thenReturn(Optional.empty());
        when(users.existsByEmailIgnoreCase(identity.email())).thenReturn(false);
        when(encoder.encode(anyString())).thenReturn("encoded-random-password");
        when(users.save(any(User.class))).thenAnswer(invocation -> {
            User saved = invocation.getArgument(0);
            saved.setId(42L);
            return saved;
        });
        when(jwt.generate(any(User.class))).thenReturn("session-token");

        var response = auth.socialLogin(identity, Role.CLIENT);

        assertEquals(Role.CLIENT, response.role());
        assertEquals(42L, response.userId());
        assertEquals("session-token", response.token());
        verify(socialIdentities).save(any());
    }

    @Test
    void socialLoginDoesNotCreatePublicDriverAccounts() {
        var identity = new SocialIdentityVerifier.VerifiedIdentity(
                SocialProvider.FACEBOOK, "facebook-subject", "unknown@example.com", "Unknown");
        when(socialIdentities.findByProviderAndSubject(identity.provider(), identity.subject()))
                .thenReturn(Optional.empty());
        when(users.findByEmailIgnoreCase(identity.email())).thenReturn(Optional.empty());

        ApiException error = assertThrows(
                ApiException.class, () -> auth.socialLogin(identity, Role.DRIVER));

        assertEquals(HttpStatus.FORBIDDEN, error.getStatus());
    }
}
