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

    @GetMapping("/me")
    public UserDto me(@AuthenticationPrincipal Long userId) { return admin.me(userId); }
}
