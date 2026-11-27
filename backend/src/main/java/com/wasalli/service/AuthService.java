package com.wasalli.service;

import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.wasalli.domain.Enums.AccountStatus;
import com.wasalli.domain.Enums.Role;
import com.wasalli.domain.LoyaltyAccount;
import com.wasalli.domain.SocialIdentity;
import com.wasalli.domain.User;
import com.wasalli.dto.Dtos.AuthResponse;
import com.wasalli.dto.Dtos.LoginRequest;
import com.wasalli.dto.Dtos.RegisterRequest;
import com.wasalli.repo.LoyaltyAccountRepository;
import com.wasalli.repo.SocialIdentityRepository;
import com.wasalli.repo.UserRepository;
import com.wasalli.security.JwtService;
import com.wasalli.web.ApiException;
import java.util.UUID;

@Service
public class AuthService {
    private final UserRepository users;
    private final SocialIdentityRepository socialIdentities;
    private final LoyaltyAccountRepository loyalty;
    private final PasswordEncoder encoder;
    private final JwtService jwt;

    public AuthService(UserRepository users, SocialIdentityRepository socialIdentities, LoyaltyAccountRepository loyalty,
                       PasswordEncoder encoder, JwtService jwt) {
        this.users = users;
        this.socialIdentities = socialIdentities;
        this.loyalty = loyalty;
        this.encoder = encoder;
        this.jwt = jwt;
    }

    /** Création de compte : inscription publique client, ou création par l'admin (restaurant, livreur). */
    @Transactional
    public User createUser(String email, String password, String fullName, String phone, Role role, String vehicle) {
        if (users.existsByEmailIgnoreCase(email)) throw ApiException.conflict("Cet email est déjà utilisé");
        User u = new User();
        u.setEmail(email.trim().toLowerCase());
        u.setPasswordHash(encoder.encode(password));
        u.setFullName(fullName.trim());
        u.setPhone(phone);
        u.setRole(role);
        u.setVehicle(vehicle);
        u = users.save(u);
        if (role == Role.CLIENT) {
            LoyaltyAccount a = new LoyaltyAccount();
            a.setUser(u);
            loyalty.save(a);
        }
        return u;
    }

    @Transactional
    public AuthResponse registerClient(RegisterRequest r) {
        User u = createUser(r.email(), r.password(), r.fullName(), r.phone(), Role.CLIENT, null);
        return new AuthResponse(jwt.generate(u), u.getRole(), u.getId(), u.getFullName());
    }

    @Transactional(readOnly = true)
    public AuthResponse login(LoginRequest r) {
        // Message identique pour email inconnu / mot de passe faux : pas d'énumération de comptes.
        User u = users.findByEmailIgnoreCase(r.email().trim())
                .filter(x -> encoder.matches(r.password(), x.getPasswordHash()))
                .orElseThrow(() -> new ApiException(HttpStatus.UNAUTHORIZED, "Email ou mot de passe incorrect"));
        if (u.getAccountStatus() != AccountStatus.ACTIVE) {
            throw ApiException.forbidden("Compte suspendu ou désactivé");
        }
        return new AuthResponse(jwt.generate(u), u.getRole(), u.getId(), u.getFullName());
    }

    @Transactional
    public AuthResponse socialLogin(SocialIdentityVerifier.VerifiedIdentity identity, Role expectedRole) {
        if (expectedRole != Role.CLIENT && expectedRole != Role.DRIVER) {
            throw ApiException.badRequest("Rôle non autorisé pour la connexion sociale");
        }

        User user = socialIdentities.findByProviderAndSubject(identity.provider(), identity.subject())
                .map(SocialIdentity::getUser)
                .orElseGet(() -> linkOrCreateSocialUser(identity, expectedRole));

        if (user.getRole() != expectedRole) {
            throw ApiException.forbidden(expectedRole == Role.DRIVER
                    ? "Ce compte n'est pas un compte livreur."
                    : "Ce compte n'est pas un compte client.");
        }
        if (user.getAccountStatus() != AccountStatus.ACTIVE) {
            throw ApiException.forbidden("Compte suspendu ou désactivé");
        }
        return new AuthResponse(jwt.generate(user), user.getRole(), user.getId(), user.getFullName());
    }

    private User linkOrCreateSocialUser(SocialIdentityVerifier.VerifiedIdentity identity, Role expectedRole) {
        User user = users.findByEmailIgnoreCase(identity.email()).orElse(null);
        if (user == null) {
            if (expectedRole != Role.CLIENT) {
                throw ApiException.forbidden("Les comptes livreurs sont créés par Wasalli.");
            }
            String name = identity.fullName();
            if (name.isBlank()) {
                String emailName = identity.email().substring(0, identity.email().indexOf('@'));
                name = emailName.isBlank() ? "Client Wasalli" : emailName;
            }
            user = createUser(identity.email(), UUID.randomUUID().toString(), name, null, Role.CLIENT, null);
        }
        if (user.getRole() != expectedRole) {
            throw ApiException.forbidden(expectedRole == Role.DRIVER
                    ? "Ce compte n'est pas un compte livreur."
                    : "Ce compte n'est pas un compte client.");
        }
        socialIdentities.save(new SocialIdentity(user, identity.provider(), identity.subject()));
        return user;
    }
}
