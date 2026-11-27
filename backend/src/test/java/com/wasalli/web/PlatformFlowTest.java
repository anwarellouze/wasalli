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

        call(post("/api/driver/deliveries/" + orderId + "/status"), driver, Map.of("status", "DELIVERED"), 200);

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
                    "paymentMethod", "CARD", "items", List.of(Map.of("productId", productId, "quantity", 1))), 409);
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
