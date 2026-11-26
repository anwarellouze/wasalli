package com.wasalli.web;

import com.wasalli.dto.Dtos.*;
import com.wasalli.service.AdminService;
import com.wasalli.service.AuthService;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api")
public class AuthController {
    private final AuthService auth;
    private final AdminService admin;

    public AuthController(AuthService auth, AdminService admin) {
        this.auth = auth;
        this.admin = admin;
    }

    /** Inscription publique : réservée aux clients. Restaurants et livreurs sont créés par l'entreprise. */
    @PostMapping("/auth/register")
    @ResponseStatus(HttpStatus.CREATED)
    public AuthResponse register(@Valid @RequestBody RegisterRequest r) { return auth.registerClient(r); }

    @PostMapping("/auth/login")
    public AuthResponse login(@Valid @RequestBody LoginRequest r) { return auth.login(r); }

    @GetMapping("/me")
    public UserDto me(@AuthenticationPrincipal Long userId) { return admin.me(userId); }
}
