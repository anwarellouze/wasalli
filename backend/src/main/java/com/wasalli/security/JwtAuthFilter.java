package com.wasalli.security;

import java.io.IOException;
import java.util.List;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import com.wasalli.domain.Enums.AccountStatus;
import com.wasalli.repo.UserRepository;

/** Authentifie la requête via l'en-tête Authorization: Bearer. Le principal est l'id utilisateur (Long). */
@Component
public class JwtAuthFilter extends OncePerRequestFilter {
    private final JwtService jwt;
    private final UserRepository users;

    public JwtAuthFilter(JwtService jwt, UserRepository users) {
        this.jwt = jwt;
        this.users = users;
    }

    @Override
    protected void doFilterInternal(HttpServletRequest req, HttpServletResponse res, FilterChain chain)
            throws ServletException, IOException {
        String header = req.getHeader("Authorization");
        if (header != null && header.startsWith("Bearer ")) {
            Long id = jwt.parseUserId(header.substring(7));
            if (id != null) {
                // Le compte est relu en base : un livreur suspendu perd immédiatement l'accès.
                users.findById(id).filter(u -> u.getAccountStatus() == AccountStatus.ACTIVE).ifPresent(u -> {
                    var auth = new UsernamePasswordAuthenticationToken(
                            u.getId(), null, List.of(new SimpleGrantedAuthority("ROLE_" + u.getRole().name())));
                    SecurityContextHolder.getContext().setAuthentication(auth);
                });
            }
        }
        chain.doFilter(req, res);
    }
}
