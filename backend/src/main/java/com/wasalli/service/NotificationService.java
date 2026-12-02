package com.wasalli.service;

import java.util.List;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.wasalli.domain.Enums.Role;
import com.wasalli.domain.Enums.AccountStatus;
import com.wasalli.domain.Notification;
import com.wasalli.domain.User;
import com.wasalli.dto.Dtos.NotificationDto;
import com.wasalli.repo.NotificationRepository;
import com.wasalli.repo.UserRepository;
import com.wasalli.web.ApiException;

/** Notifications enregistrées en base (le push FCM pourra être branché ici). */
@Service
public class NotificationService {
    private final NotificationRepository repo;
    private final UserRepository users;

    public NotificationService(NotificationRepository repo, UserRepository users) {
        this.repo = repo;
        this.users = users;
    }

    @Transactional
    public void notify(User user, String title, String message) {
        Notification n = new Notification();
        n.setUser(user);
        n.setTitle(title);
        n.setMessage(message);
        repo.save(n);
    }

    @Transactional
    public void notifyAdmins(String title, String message) {
        users.findByRole(Role.ADMIN).forEach(a -> notify(a, title, message));
    }

    @Transactional
    public void notifyActiveClients(String title, String message) {
        users.findByRoleAndAccountStatus(Role.CLIENT, AccountStatus.ACTIVE)
                .forEach(client -> notify(client, title, message));
    }

    @Transactional(readOnly = true)
    public List<NotificationDto> mine(Long userId) {
        return repo.findByUserIdOrderByCreatedAtDesc(userId).stream()
                .map(n -> new NotificationDto(n.getId(), n.getTitle(), n.getMessage(), n.isRead(), n.getCreatedAt())).toList();
    }

    @Transactional
    public void markRead(Long userId, Long id) {
        Notification n = repo.findById(id).filter(x -> x.getUser().getId().equals(userId)).orElseThrow(() -> ApiException.notFound("Notification"));
        n.setRead(true);
    }
}
