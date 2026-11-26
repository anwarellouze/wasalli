package com.wasalli.web;

import com.wasalli.dto.Dtos.*;
import com.wasalli.service.CatalogData;
import com.wasalli.service.MenuService;
import com.wasalli.service.RestaurantService;
import java.util.List;
import org.springframework.web.bind.annotation.*;

/** Consultation sans compte : recherche de restaurants, détails, menus (sections 7, 11, 13). */
@RestController
@RequestMapping("/api/public")
public class PublicController {
    private final RestaurantService restaurants;
    private final MenuService menus;

    public PublicController(RestaurantService restaurants, MenuService menus) {
        this.restaurants = restaurants;
        this.menus = menus;
    }

    @GetMapping("/catalog")
    public CatalogDto catalog() {
        return new CatalogDto(CatalogData.RESTAURANT_TYPES, CatalogData.CUISINES, CatalogData.FOOD_CATEGORIES);
    }

    /** availability : OPEN | LATER | CLOSED. Les restaurants ouverts sont renvoyés en premier. */
    @GetMapping("/restaurants")
    public List<RestaurantSummary> search(@RequestParam(required = false) String q, @RequestParam(required = false) String type,
                                          @RequestParam(required = false) String cuisine, @RequestParam(required = false) String specialty,
                                          @RequestParam(required = false) String availability, @RequestParam(required = false) Double lat,
                                          @RequestParam(required = false) Double lng) {
        return restaurants.search(q, type, cuisine, specialty, availability, lat, lng);
    }

    @GetMapping("/restaurants/{id}")
    public RestaurantDetails details(@PathVariable Long id) { return restaurants.details(id); }

    @GetMapping("/restaurants/{id}/menu")
    public MenuDto menu(@PathVariable Long id) { return menus.menu(id); }

    @GetMapping("/restaurants/{id}/similar-open")
    public List<RestaurantSummary> similarOpen(@PathVariable Long id) { return restaurants.similarOpen(id); }
}
