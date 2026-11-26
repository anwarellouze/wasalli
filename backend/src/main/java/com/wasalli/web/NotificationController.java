package com.wasalli.web;

import com.wasalli.dto.Dtos.NotificationDto;
import com.wasalli.service.NotificationService;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/notifications")
public class NotificationController {
    private final NotificationService notifications;

    public NotificationController(NotificationService notifications) { this.notifications = notifications; }

    @GetMapping
    public List<NotificationDto> mine(@AuthenticationPrincipal Long uid) { return notifications.mine(uid); }

    @PostMapping("/{id}/read")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void read(@AuthenticationPrincipal Long uid, @PathVariable Long id) { notifications.markRead(uid, id); }
}
