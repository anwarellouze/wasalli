package com.wasalli.service;

import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.wasalli.config.WasalliProperties;
import com.wasalli.domain.Enums.AccountStatus;
import com.wasalli.domain.Enums.Role;
import com.wasalli.domain.LoyaltyAccount;
import com.wasalli.domain.PasswordResetCode;
import com.wasalli.domain.SocialIdentity;
import com.wasalli.domain.User;
import com.wasalli.dto.Dtos.AuthResponse;
import com.wasalli.dto.Dtos.ForgotPasswordResponse;
import com.wasalli.dto.Dtos.LoginRequest;
import com.wasalli.dto.Dtos.RegisterRequest;
import com.wasalli.dto.Dtos.ResetPasswordRequest;
import com.wasalli.dto.Dtos.VerifyResetCodeRequest;
import com.wasalli.repo.LoyaltyAccountRepository;
import com.wasalli.repo.PasswordResetCodeRepository;
import com.wasalli.repo.SocialIdentityRepository;
import com.wasalli.repo.UserRepository;
import com.wasalli.security.JwtService;
import com.wasalli.web.ApiException;
import java.security.SecureRandom;
import java.time.LocalDateTime;
import java.util.UUID;

@Service
public class AuthService {
    private static final SecureRandom RANDOM = new SecureRandom();
    private final UserRepository users;
    private final SocialIdentityRepository socialIdentities;
    private final LoyaltyAccountRepository loyalty;
    private final PasswordResetCodeRepository resetCodes;
    private final PasswordEncoder encoder;
    private final JwtService jwt;
    private final WasalliProperties props;

    public AuthService(UserRepository users, SocialIdentityRepository socialIdentities, LoyaltyAccountRepository loyalty,
                       PasswordResetCodeRepository resetCodes, PasswordEncoder encoder, JwtService jwt, WasalliProperties props) {
        this.users = users;
        this.socialIdentities = socialIdentities;
        this.loyalty = loyalty;
        this.resetCodes = resetCodes;
        this.encoder = encoder;
        this.jwt = jwt;
        this.props = props;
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

    @Transactional
    public ForgotPasswordResponse requestPasswordReset(String rawEmail) {
        String email = rawEmail.trim().toLowerCase();
        User user = users.findByEmailIgnoreCase(email).orElse(null);
        if (user == null) {
            return new ForgotPasswordResponse("Si un compte existe pour cet email, un code à 4 chiffres a été généré.", null);
        }
        resetCodes.deleteByEmailIgnoreCase(email);
        String code = String.format("%04d", RANDOM.nextInt(10000));
        PasswordResetCode entry = new PasswordResetCode();
        entry.setEmail(email);
        entry.setCode(code);
        entry.setExpiresAt(LocalDateTime.now().plusMinutes(15));
        resetCodes.save(entry);
        return new ForgotPasswordResponse(
                "Un code de vérification à 4 chiffres a été envoyé à " + email + ".",
                props.seedDemoData() ? code : null);
    }

    @Transactional
    public void verifyResetCode(VerifyResetCodeRequest r) {
        PasswordResetCode entry = validResetCode(r.email(), r.code());
        entry.setVerified(true);
        resetCodes.save(entry);
    }

    @Transactional
    public void resetPassword(ResetPasswordRequest r) {
        PasswordResetCode entry = validResetCode(r.email(), r.code());
        User user = users.findByEmailIgnoreCase(entry.getEmail())
                .orElseThrow(() -> ApiException.notFound("Utilisateur"));
        user.setPasswordHash(encoder.encode(r.newPassword()));
        users.save(user);
        resetCodes.deleteByEmailIgnoreCase(entry.getEmail());
    }

    private PasswordResetCode validResetCode(String rawEmail, String rawCode) {
        String email = rawEmail.trim().toLowerCase();
        String code = rawCode.trim();
        PasswordResetCode entry = resetCodes.findTopByEmailIgnoreCaseOrderByCreatedAtDesc(email)
                .orElseThrow(() -> ApiException.badRequest("Code invalide ou expiré"));
        if (entry.getExpiresAt().isBefore(LocalDateTime.now()) || !entry.getCode().equals(code)) {
            throw ApiException.badRequest("Code invalide ou expiré");
        }
        return entry;
    }
}
