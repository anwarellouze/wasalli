package com.wasalli.web;

import com.wasalli.dto.Dtos.*;
import com.wasalli.service.AdminService;
import com.wasalli.service.AuthService;
import com.wasalli.service.SocialIdentityVerifier;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api")
public class AuthController {
    private final AuthService auth;
    private final AdminService admin;
    private final SocialIdentityVerifier socialIdentityVerifier;

    public AuthController(AuthService auth, AdminService admin, SocialIdentityVerifier socialIdentityVerifier) {
        this.auth = auth;
        this.admin = admin;
        this.socialIdentityVerifier = socialIdentityVerifier;
    }

    /** Inscription publique : réservée aux clients. Restaurants et livreurs sont créés par l'entreprise. */
    @PostMapping("/auth/register")
    @ResponseStatus(HttpStatus.CREATED)
    public AuthResponse register(@Valid @RequestBody RegisterRequest r) { return auth.registerClient(r); }

    @PostMapping("/auth/login")
    public AuthResponse login(@Valid @RequestBody LoginRequest r) { return auth.login(r); }

    @PostMapping("/auth/social")
    public AuthResponse socialLogin(@Valid @RequestBody SocialLoginRequest r) {
        return auth.socialLogin(socialIdentityVerifier.verify(r.provider(), r.credential()), r.role());
    }

    @PostMapping("/auth/forgot-password")
    public ForgotPasswordResponse forgotPassword(@Valid @RequestBody ForgotPasswordRequest r) {
        return auth.requestPasswordReset(r.email());
    }

    @PostMapping("/auth/verify-reset-code")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void verifyResetCode(@Valid @RequestBody VerifyResetCodeRequest r) {
        auth.verifyResetCode(r);
    }

    @PostMapping("/auth/reset-password")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void resetPassword(@Valid @RequestBody ResetPasswordRequest r) {
        auth.resetPassword(r);
    }

    @GetMapping("/me")
    public UserDto me(@AuthenticationPrincipal Long userId) { return admin.me(userId); }

    @PutMapping("/me")
    public UserDto updateMe(@AuthenticationPrincipal Long userId, @Valid @RequestBody ProfileUpdateRequest r) {
        return admin.updateMe(userId, r);
    }
}
