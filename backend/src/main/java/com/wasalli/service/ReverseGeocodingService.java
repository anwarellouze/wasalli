package com.wasalli.service;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.TimeUnit;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.wasalli.dto.Dtos.ReverseGeocodeDto;
import com.wasalli.web.ApiException;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

@Service
public class ReverseGeocodingService {
    private static final long REQUEST_INTERVAL_NANOS = TimeUnit.SECONDS.toNanos(1);
    private static final double CACHE_PRECISION = 100_000;

    private record CoordinateKey(long latitude, long longitude) {}

    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();
    private final ObjectMapper json;
    private final String baseUrl;
    private final ConcurrentHashMap<CoordinateKey, ReverseGeocodeDto> cache = new ConcurrentHashMap<>();
    private long nextRequestAtNanos;

    public ReverseGeocodingService(ObjectMapper json,
                                   @Value("${wasalli.geocoding.nominatim-base-url}") String baseUrl) {
        this.json = json;
        this.baseUrl = baseUrl.replaceAll("/+$", "");
    }

    public ReverseGeocodeDto reverse(double latitude, double longitude) {
        if (!Double.isFinite(latitude) || latitude < -90 || latitude > 90 ||
            !Double.isFinite(longitude) || longitude < -180 || longitude > 180) {
            throw ApiException.badRequest("Coordonnées GPS invalides");
        }

        CoordinateKey key = new CoordinateKey(
                Math.round(latitude * CACHE_PRECISION),
                Math.round(longitude * CACHE_PRECISION));
        ReverseGeocodeDto cached = cache.get(key);
        if (cached != null) return cached;

        waitForRequestSlot();
        URI uri = URI.create(baseUrl + "/reverse?format=jsonv2&addressdetails=1&zoom=18&lat="
                + latitude + "&lon=" + longitude);
        HttpRequest request = HttpRequest.newBuilder(uri)
                .timeout(Duration.ofSeconds(8))
                .header("Accept", "application/json")
                .header("Accept-Language", "fr")
                .header("User-Agent", "Wasalli/1.0 (+https://github.com/anwarellouze/wasalli)")
                .GET()
                .build();

        try {
            HttpResponse<String> response = http.send(request, HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() != 200) {
                throw unavailable();
            }
            JsonNode result = json.readTree(response.body());
            JsonNode address = result.path("address");
            String line = streetLine(address);
            String city = firstText(address, "city", "town", "village", "municipality", "city_district", "county", "state");
            if (line == null) line = result.path("display_name").asText(null);
            if (line == null || line.isBlank()) {
                throw new ApiException(HttpStatus.NOT_FOUND, "Adresse introuvable pour cette position");
            }
            ReverseGeocodeDto found = new ReverseGeocodeDto(line, city);
            cache.putIfAbsent(key, found);
            return cache.get(key);
        } catch (InterruptedException error) {
            Thread.currentThread().interrupt();
            throw unavailable();
        } catch (IOException error) {
            throw unavailable();
        }
    }

    private void waitForRequestSlot() {
        synchronized (this) {
            long waitNanos = nextRequestAtNanos - System.nanoTime();
            if (waitNanos > 0) {
                long millis = TimeUnit.NANOSECONDS.toMillis(waitNanos);
                int nanos = (int) (waitNanos - TimeUnit.MILLISECONDS.toNanos(millis));
                try {
                    Thread.sleep(millis, nanos);
                } catch (InterruptedException error) {
                    Thread.currentThread().interrupt();
                    throw unavailable();
                }
            }
            nextRequestAtNanos = System.nanoTime() + REQUEST_INTERVAL_NANOS;
        }
    }

    private static String streetLine(JsonNode address) {
        String road = firstText(address, "road", "pedestrian", "residential", "footway", "path", "cycleway");
        String number = address.path("house_number").asText("").trim();
        if (road != null) return number.isEmpty() ? road : number + " " + road;
        return firstText(address, "neighbourhood", "suburb", "quarter", "hamlet", "village");
    }

    private static String firstText(JsonNode object, String... names) {
        for (String name : names) {
            String value = object.path(name).asText("").trim();
            if (!value.isEmpty()) return value;
        }
        return null;
    }

    private static ApiException unavailable() {
        return new ApiException(HttpStatus.BAD_GATEWAY,
                "Le service de localisation est temporairement indisponible. Saisissez l'adresse manuellement.");
    }
}
