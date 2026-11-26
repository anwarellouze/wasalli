package com.wasalli.service;

import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

@Component
public class ClosureScheduler {
    private final RestaurantService service;
    private final AdminService admin;

    public ClosureScheduler(RestaurantService service, AdminService admin) {
        this.service = service;
        this.admin = admin;
    }

    /** Une fois par heure : les abonnements dont la date de fin est dépassée passent en EXPIRED. */
    @Scheduled(fixedDelay = 3_600_000, initialDelay = 30_000)
    public void expireSubscriptions() { admin.expireSubscriptions(); }

    @Scheduled(fixedDelay = 60_000)
    public void refresh() { service.refreshClosureStatuses(); }
}
