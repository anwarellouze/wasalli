package com.wasalli.web;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.DayOfWeek;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.wasalli.domain.Promotion;
import com.wasalli.repo.PromotionRepository;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

/**
 * Parcours complet sur le profil dev (H2 + données de démonstration) :
 * restaurant ouvert -> commande -> préparation -> livreur -> livraison GPS -> fidélité, pourboire, avis ;
 * puis fermeture exceptionnelle et contrôle d'accès par rôle.
 */
@SpringBootTest
@AutoConfigureMockMvc
class PlatformFlowTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper om;
    @Autowired PromotionRepository promotions;

    private JsonNode json(MvcResult r) throws Exception { return om.readTree(r.getResponse().getContentAsString()); }

    private MockHttpServletRequestBuilder as(MockHttpServletRequestBuilder b, String token) {
        return token == null ? b : b.header("Authorization", "Bearer " + token);
    }

    private JsonNode call(MockHttpServletRequestBuilder b, String token, Object body, int expected) throws Exception {
        b = as(b, token);
        if (body != null) b = b.contentType(MediaType.APPLICATION_JSON).content(om.writeValueAsString(body));
        MvcResult r = mvc.perform(b).andExpect(status().is(expected)).andReturn();
        String s = r.getResponse().getContentAsString();
        return s.isBlank() ? null : om.readTree(s);
    }

    private String login(String email, String password) throws Exception {
        return call(post("/api/auth/login"), null, Map.of("email", email, "password", password), 200).get("token").asText();
    }

    @Test
    void allowsFlutterWebDevelopmentOrigin() throws Exception {
        MvcResult result = mvc.perform(options("/api/auth/login")
                        .header("Origin", "http://localhost:4202")
                        .header("Access-Control-Request-Method", "POST")
                        .header("Access-Control-Request-Headers", "content-type"))
                .andExpect(status().isOk())
                .andReturn();

        assertEquals("http://localhost:4202", result.getResponse().getHeader("Access-Control-Allow-Origin"));
    }

    @Test
    void createsRestaurantWithInitialProductsAvailable() throws Exception {
        String admin = login("admin@wasalli.tn", "Admin123!");
        String suffix = java.util.UUID.randomUUID().toString();
        JsonNode restaurant = call(post("/api/admin/restaurants"), admin, Map.of(
                "ownerEmail", "initial-" + suffix + "@wasalli.tn",
                "ownerPassword", "Demo12345!",
                "ownerName", "Initial Menu Owner",
                "restaurant", Map.of("name", "Initial Menu " + suffix, "types", List.of("Pizzeria"),
                        "cuisines", List.of("Tunisienne"), "specialties", List.of()),
                "initialCategories", List.of("Plats"),
                "initialProducts", List.of(Map.of("name", "Initial Product", "description", "Ready to order",
                        "price", 12.5, "categoryName", "Plats"))), 201);

        JsonNode menu = call(get("/api/admin/restaurants/" + restaurant.get("id").asLong() + "/menu"), admin, null, 200);
        assertEquals(1, menu.get("categories").size());
        assertEquals("Plats", menu.get("categories").get(0).get("name").asText());
        assertEquals(1, menu.get("products").size());
        assertEquals("Initial Product", menu.get("products").get(0).get("name").asText());
        assertTrue(menu.get("products").get(0).get("available").asBoolean());
        assertEquals(menu.get("categories").get(0).get("id").asLong(), menu.get("products").get(0).get("categoryId").asLong());
    }

    @Test
    void fullOrderLifecycle() throws Exception {
        String resto = login("resto@wasalli.tn", "Demo12345!");
        String client = login("client@wasalli.tn", "Demo12345!");
        String driver = login("driver@wasalli.tn", "Demo12345!");

        // Le restaurant est ouvert 24h/24 pour que le test ne dépende pas de l'heure d'exécution.
        List<Map<String, String>> hours = new ArrayList<>();
        for (DayOfWeek d : DayOfWeek.values()) hours.add(Map.of("day", d.name(), "open", "00:00", "close", "23:59"));
        call(put("/api/restaurant/hours"), resto, hours, 200);

        JsonNode list = call(get("/api/public/restaurants").param("q", "pizza").param("availability", "OPEN"), null, null, 200);
        assertTrue(list.size() >= 1);
        JsonNode fouchy = list.get(0);
        assertEquals("Fouchy Food", fouchy.get("name").asText());
        assertTrue(fouchy.get("canOrder").asBoolean());
        long restaurantId = fouchy.get("id").asLong();

        JsonNode menu = call(get("/api/public/restaurants/" + restaurantId + "/menu"), null, null, 200);
        long margherita = 0;
        for (JsonNode p : menu.get("products")) if (p.get("name").asText().equals("Margherita")) margherita = p.get("id").asLong();
        assertTrue(margherita > 0);

        JsonNode address = call(post("/api/client/addresses"), client,
                Map.of("label", "Maison", "line", "Rue de Marseille", "city", "Tunis", "latitude", 36.81, "longitude", 10.18), 201);

        // Devis : 2 x 9 DT + 3 DT de livraison
        Map<String, Object> items = Map.of("productId", margherita, "quantity", 2);
        JsonNode quote = call(post("/api/client/cart/quote"), client, Map.of("restaurantId", restaurantId, "items", List.of(items)), 200);
        assertEquals(21.0, quote.get("total").asDouble(), 0.001);

        JsonNode order = call(post("/api/client/orders"), client, Map.of("restaurantId", restaurantId, "addressId", address.get("id").asLong(),
                "paymentMethod", "CASH_ON_DELIVERY", "items", List.of(items)), 201);
        long orderId = order.get("id").asLong();
        assertEquals("PENDING", order.get("status").asText());

        // Le livreur ne voit rien tant que la commande n'est pas prête ; le client ne peut pas accepter à la place du restaurant.
        assertEquals(0, call(get("/api/driver/deliveries/available"), driver, null, 200).size());
        call(post("/api/restaurant/orders/" + orderId + "/accept"), client, null, 403);
        call(post("/api/restaurant/orders/" + orderId + "/ready"), resto, null, 409); // transition interdite

        call(post("/api/restaurant/orders/" + orderId + "/accept"), resto, null, 200);
        call(post("/api/restaurant/orders/" + orderId + "/preparing"), resto, null, 200);
        call(post("/api/restaurant/orders/" + orderId + "/ready"), resto, null, 200);

        assertEquals(1, call(get("/api/driver/deliveries/available"), driver, null, 200).size());
        call(post("/api/driver/deliveries/" + orderId + "/accept"), driver, null, 200);
        call(post("/api/driver/deliveries/" + orderId + "/status"), driver, Map.of("status", "PICKED_UP"), 200);
        call(post("/api/driver/deliveries/" + orderId + "/status"), driver, Map.of("status", "ON_DELIVERY"), 200);
        call(post("/api/driver/deliveries/" + orderId + "/location"), driver, Map.of("latitude", 36.80, "longitude", 10.18), 204);
        call(post("/api/driver/deliveries/" + orderId + "/incident"), driver, Map.of("reason", "TRAFFIC", "delayMinutes", 15), 201);

        JsonNode tracking = call(get("/api/client/orders/" + orderId + "/tracking"), client, null, 200);
        assertEquals("ON_DELIVERY", tracking.get("status").asText());
        assertFalse(tracking.get("driverLat").isNull());
        assertFalse(tracking.get("lastUpdatedAt").isNull());
        assertEquals(15, tracking.get("delayMinutes").asInt());

        assertEquals(0, call(get("/api/client/orders/" + orderId + "/messages"), client, null, 200).size());
        call(get("/api/client/orders/" + orderId + "/messages"), driver, null, 403);
        call(get("/api/driver/deliveries/" + orderId + "/messages"), client, null, 403);
        String otherClient = call(post("/api/auth/register"), null,
                Map.of("email", "other-" + java.util.UUID.randomUUID() + "@wasalli.tn", "password", "Demo12345!", "fullName", "Other Client"), 201)
                .get("token").asText();
        call(get("/api/client/orders/" + orderId + "/messages"), otherClient, null, 404);
        JsonNode clientMessage = call(post("/api/client/orders/" + orderId + "/messages"), client,
                Map.of("body", "I am waiting outside."), 201);
        assertEquals("I am waiting outside.", clientMessage.get("body").asText());
        assertEquals(1, call(get("/api/driver/deliveries/" + orderId + "/messages"), driver, null, 200).size());
        call(post("/api/driver/deliveries/" + orderId + "/messages"), driver, Map.of("body", "J'arrive."), 201);
        assertEquals(2, call(get("/api/client/orders/" + orderId + "/messages"), client, null, 200).size());
        call(post("/api/client/orders/" + orderId + "/messages"), client, Map.of("body", "   "), 400);

        call(post("/api/driver/deliveries/" + orderId + "/status"), driver, Map.of("status", "DELIVERED"), 200);
        call(post("/api/client/orders/" + orderId + "/messages"), client, Map.of("body", "Merci"), 409);

        // Fidélité : 1 DT = 1 point sur le sous-total (18)
        assertEquals(18, call(get("/api/client/loyalty"), client, null, 200).get("points").asInt());

        JsonNode tipped = call(post("/api/client/orders/" + orderId + "/tip"), client, Map.of("amount", 2), 200);
        assertEquals(23.0, tipped.get("total").asDouble(), 0.001);
        call(post("/api/client/orders/" + orderId + "/tip"), client, Map.of("amount", 2), 409); // un seul pourboire

        call(post("/api/client/orders/" + orderId + "/review"), client, Map.of("restaurantRating", 5, "driverRating", 4, "comment", "Très bien"), 201);
        call(post("/api/client/orders/" + orderId + "/review"), client, Map.of("restaurantRating", 5), 409);

        JsonNode earnings = call(get("/api/driver/earnings"), driver, null, 200);
        assertEquals(1, earnings.get("deliveries").asInt());
        assertEquals(2.0, earnings.get("tips").asDouble(), 0.001);
        assertEquals(earnings.get("total").asDouble(), earnings.get("availableBalance").asDouble(), 0.001);

        // Retrait livreur, avis publics/client/livreur et recherche de plats
        call(post("/api/driver/withdrawals"), driver, Map.of("amount", 1.5, "destination", "Mastercard •••• 436"), 201);
        JsonNode afterWithdraw = call(get("/api/driver/earnings"), driver, null, 200);
        assertEquals(1.5, afterWithdraw.get("withdrawn").asDouble(), 0.001);
        assertEquals(afterWithdraw.get("total").asDouble() - 1.5, afterWithdraw.get("availableBalance").asDouble(), 0.001);
        assertEquals(1, call(get("/api/driver/withdrawals"), driver, null, 200).size());

        JsonNode driverReviews = call(get("/api/driver/reviews"), driver, null, 200);
        assertEquals(1, driverReviews.get("totalReviews").asInt());
        assertEquals(4.0, driverReviews.get("averageRating").asDouble(), 0.001);
        assertEquals(1, call(get("/api/client/reviews"), client, null, 200).size());
        assertEquals(1, call(get("/api/public/restaurants/" + restaurantId + "/reviews"), null, null, 200).size());
        assertTrue(call(get("/api/public/dishes").param("q", "Margherita"), null, null, 200).size() >= 1);

        // Édition de profil & d'adresse + paiement par carte
        JsonNode updatedMe = call(put("/api/me"), client, Map.of("fullName", "Client Démo", "phone", "+21620000002", "bio", "Fan de pizza"), 200);
        assertEquals("Fan de pizza", updatedMe.get("bio").asText());
        JsonNode updatedAddr = call(put("/api/client/addresses/" + address.get("id").asLong()), client,
                Map.of("label", "Travail", "line", "Avenue Habib Bourguiba", "street", "Rue 1", "postalCode", "1000", "apartment", "4B", "city", "Tunis"), 200);
        assertEquals("Travail", updatedAddr.get("label").asText());
        assertEquals("4B", updatedAddr.get("apartment").asText());

        call(post("/api/client/orders"), client, Map.of("restaurantId", restaurantId, "addressId", address.get("id").asLong(),
                "paymentMethod", "CARD", "items", List.of(items)), 400);
    }

    @Test
    void restaurantPromotionsAreScopedAppliedAndAnnounced() throws Exception {
        String resto = login("resto@wasalli.tn", "Demo12345!");
        String client = login("client@wasalli.tn", "Demo12345!");
        JsonNode profile = call(get("/api/restaurant/profile"), resto, null, 200);
        long restaurantId = profile.get("id").asLong();

        List<Map<String, String>> hours = new ArrayList<>();
        for (DayOfWeek d : DayOfWeek.values()) hours.add(Map.of("day", d.name(), "open", "00:00", "close", "23:59"));
        call(put("/api/restaurant/hours"), resto, hours, 200);

        JsonNode menu = call(get("/api/public/restaurants/" + restaurantId + "/menu"), null, null, 200);
        long productId = 0;
        for (JsonNode product : menu.get("products")) {
            if (product.get("name").asText().equals("Margherita")) productId = product.get("id").asLong();
        }
        assertTrue(productId > 0);

        String expiresAt = LocalDateTime.now(ZoneId.of("Africa/Tunis")).plusDays(3).withNano(0).toString();
        call(post("/api/restaurant/promotions"), client,
                Map.of("code", "WELCOME10", "type", "PERCENTAGE", "value", 10, "expiresAt", expiresAt), 403);
        JsonNode created = call(post("/api/restaurant/promotions"), resto,
                Map.of("code", "welcome10", "description", "Offre de bienvenue", "type", "PERCENTAGE",
                        "value", 10, "expiresAt", expiresAt), 201);
        assertEquals("WELCOME10", created.get("code").asText());
        call(post("/api/restaurant/promotions"), resto,
                Map.of("code", "WELCOME10", "type", "FIXED", "value", 5, "expiresAt", expiresAt), 409);
        call(post("/api/restaurant/promotions"), resto,
                Map.of("code", "TOOLARGE", "type", "PERCENTAGE", "value", 101, "expiresAt", expiresAt), 400);

        JsonNode clientNotifications = call(get("/api/notifications"), client, null, 200);
        boolean notified = false;
        for (JsonNode notification : clientNotifications) {
            if (notification.get("title").asText().equals("Promotion chez Fouchy Food")
                    && notification.get("message").asText().contains("WELCOME10")) notified = true;
        }
        assertTrue(notified);

        List<Map<String, Object>> items = List.of(Map.of("productId", productId, "quantity", 2));
        JsonNode quote = call(post("/api/client/cart/quote"), client,
                Map.of("restaurantId", restaurantId, "items", items, "promotionCode", "welcome10"), 200);
        assertEquals(1.8, quote.get("discount").asDouble(), 0.001);
        assertEquals("WELCOME10", quote.get("promotionCode").asText());
        assertEquals(19.2, quote.get("total").asDouble(), 0.001);
        call(post("/api/client/cart/quote"), client,
                Map.of("restaurantId", restaurantId, "items", items, "promotionCode", "INVALID"), 400);

        JsonNode fixed = call(post("/api/restaurant/promotions"), resto,
                Map.of("code", "FIXED20", "type", "FIXED", "value", 20, "expiresAt", expiresAt), 201);
        JsonNode cappedQuote = call(post("/api/client/cart/quote"), client,
                Map.of("restaurantId", restaurantId, "items", items, "promotionCode", "FIXED20"), 200);
        assertEquals(18.0, cappedQuote.get("discount").asDouble(), 0.001);
        assertEquals(3.0, cappedQuote.get("total").asDouble(), 0.001);
        Promotion expiring = promotions.findById(fixed.get("id").asLong()).orElseThrow();
        expiring.setExpiresAt(LocalDateTime.now(ZoneId.of("Africa/Tunis")).minusMinutes(1));
        promotions.save(expiring);
        call(post("/api/client/cart/quote"), client,
                Map.of("restaurantId", restaurantId, "items", items, "promotionCode", "FIXED20"), 409);

        JsonNode address = call(post("/api/client/addresses"), client,
                Map.of("label", "Maison", "line", "Rue de Marseille", "city", "Tunis"), 201);
        JsonNode order = call(post("/api/client/orders"), client,
                Map.of("restaurantId", restaurantId, "addressId", address.get("id").asLong(),
                        "paymentMethod", "CASH_ON_DELIVERY", "items", items, "promotionCode", "WELCOME10"), 201);
        assertEquals("WELCOME10", order.get("promotionCode").asText());
        assertEquals(1.8, order.get("discount").asDouble(), 0.001);

        call(patch("/api/restaurant/promotions/" + created.get("id").asLong() + "/active").param("active", "false"),
                resto, null, 200);
        call(post("/api/client/cart/quote"), client,
                Map.of("restaurantId", restaurantId, "items", items, "promotionCode", "WELCOME10"), 409);
        assertEquals(2, call(get("/api/restaurant/promotions"), resto, null, 200).size());
        call(post("/api/restaurant/orders/" + order.get("id").asLong() + "/reject"), resto,
                Map.of("reason", "Nettoyage du test"), 200);
    }

    @Test
    void passwordResetOtpFlow() throws Exception {
        call(post("/api/auth/register"), null, Map.of("email", "otp.user@wasalli.tn", "password", "Password123!", "fullName", "OTP User"), 201);
        JsonNode forgot = call(post("/api/auth/forgot-password"), null, Map.of("email", "otp.user@wasalli.tn"), 200);
        String code = forgot.get("devCode").asText();
        assertEquals(4, code.length());
        call(post("/api/auth/verify-reset-code"), null, Map.of("email", "otp.user@wasalli.tn", "code", code), 204);
        call(post("/api/auth/reset-password"), null, Map.of("email", "otp.user@wasalli.tn", "code", code, "newPassword", "NewPassword123!"), 204);
        assertNotNull(call(post("/api/auth/login"), null, Map.of("email", "otp.user@wasalli.tn", "password", "NewPassword123!"), 200).get("token"));
    }

    @Test
    void closedRestaurantCannotReceiveOrders() throws Exception {
        String resto = login("resto@wasalli.tn", "Demo12345!");
        String client = login("client@wasalli.tn", "Demo12345!");
        List<Map<String, String>> hours = new ArrayList<>();
        for (DayOfWeek d : DayOfWeek.values()) hours.add(Map.of("day", d.name(), "open", "00:00", "close", "23:59"));
        call(put("/api/restaurant/hours"), resto, hours, 200);

        long restaurantId = call(get("/api/public/restaurants").param("q", "Fouchy"), null, null, 200).get(0).get("id").asLong();
        long productId = call(get("/api/public/restaurants/" + restaurantId + "/menu"), null, null, 200).get("products").get(0).get("id").asLong();
        JsonNode address = call(post("/api/client/addresses"), client,
                Map.of("label", "Bureau", "line", "Lac 1", "city", "Tunis", "latitude", 36.83, "longitude", 10.23), 201);

        String end = LocalDateTime.now(ZoneId.of("Africa/Tunis")).plusHours(2).withNano(0).toString();
        JsonNode closure = call(post("/api/restaurant/closures"), resto, Map.of("endDatetime", end, "reason", "MAINTENANCE"), 201);
        try {
            JsonNode details = call(get("/api/public/restaurants/" + restaurantId), null, null, 200);
            assertEquals("TEMPORARILY_CLOSED", details.get("restaurant").get("openingStatus").asText());
            assertFalse(details.get("restaurant").get("canOrder").asBoolean());

            call(post("/api/client/orders"), client, Map.of("restaurantId", restaurantId, "addressId", address.get("id").asLong(),
                    "paymentMethod", "CASH_ON_DELIVERY", "items", List.of(Map.of("productId", productId, "quantity", 1))), 409);
        } finally {
            call(delete("/api/restaurant/closures/" + closure.get("id").asLong()), resto, null, 200);
        }
        assertTrue(call(get("/api/public/restaurants/" + restaurantId), null, null, 200).get("restaurant").get("canOrder").asBoolean());
    }

    @Test
    void accessControlByRole() throws Exception {
        String client = login("client@wasalli.tn", "Demo12345!");
        call(get("/api/admin/stats"), null, null, 401);
        call(get("/api/admin/stats"), client, null, 403);
        call(get("/api/driver/earnings"), client, null, 403);
        call(get("/api/restaurant/orders"), client, null, 403);

        String admin = login("admin@wasalli.tn", "Admin123!");
        assertNotNull(call(get("/api/admin/stats"), admin, null, 200));
        call(post("/api/auth/login"), null, Map.of("email", "client@wasalli.tn", "password", "mauvais"), 401);
    }

    @Test
    void adminSuspensionCutsDriverAccessImmediately() throws Exception {
        String admin = login("admin@wasalli.tn", "Admin123!");
        String driver = login("driver@wasalli.tn", "Demo12345!");
        long driverId = 0;
        for (JsonNode d : call(get("/api/admin/drivers"), admin, null, 200)) if (d.get("email").asText().equals("driver@wasalli.tn")) driverId = d.get("id").asLong();
        assertTrue(driverId > 0);
        call(patch("/api/admin/users/" + driverId + "/status"), admin, Map.of("status", "SUSPENDED"), 200);
        try {
            call(get("/api/driver/earnings"), driver, null, 401);
        } finally {
            call(patch("/api/admin/users/" + driverId + "/status"), admin, Map.of("status", "ACTIVE"), 200);
        }
        call(get("/api/driver/earnings"), driver, null, 200);
    }
}
