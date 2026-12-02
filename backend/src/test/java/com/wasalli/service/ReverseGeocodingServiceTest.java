package com.wasalli.service;

import static org.junit.jupiter.api.Assertions.assertEquals;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.atomic.AtomicInteger;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

class ReverseGeocodingServiceTest {
    private HttpServer server;
    private final AtomicInteger requests = new AtomicInteger();
    private ReverseGeocodingService service;

    @BeforeEach
    void startServer() throws IOException {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/reverse", exchange -> {
            requests.incrementAndGet();
            byte[] body = """
                    {"address":{"house_number":"12","road":"Rue Habib Bourguiba","city":"Tunis"}}
                    """.getBytes(StandardCharsets.UTF_8);
            exchange.getResponseHeaders().set("Content-Type", "application/json");
            exchange.sendResponseHeaders(200, body.length);
            try (var output = exchange.getResponseBody()) {
                output.write(body);
            }
        });
        server.start();
        service = new ReverseGeocodingService(
                new ObjectMapper(),
                "http://127.0.0.1:" + server.getAddress().getPort());
    }

    @AfterEach
    void stopServer() {
        server.stop(0);
    }

    @Test
    void resolvesAddressAndCachesRepeatedCoordinates() {
        var first = service.reverse(36.8, 10.18);
        var second = service.reverse(36.800001, 10.180001);

        assertEquals("12 Rue Habib Bourguiba", first.address());
        assertEquals("Tunis", first.city());
        assertEquals(first, second);
        assertEquals(1, requests.get());
    }
}
