package com.wasalli.service;

import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/** Référentiels du cahier des charges (sections 5 et 6). */
public final class CatalogData {
    private CatalogData() {}

    public static final Map<String, List<String>> RESTAURANT_TYPES = new LinkedHashMap<>();
    public static final List<String> CUISINES = List.of("Tunisienne", "Italienne", "Française", "Américaine", "Mexicaine",
            "Libanaise", "Turque", "Marocaine", "Indienne", "Chinoise", "Japonaise", "Coréenne", "Thaïlandaise",
            "Méditerranéenne", "Orientale", "Internationale");
    public static final List<String> FOOD_CATEGORIES = List.of("Pizza", "Burgers", "Sandwichs", "Fast-food tunisien",
            "Plats tunisiens", "Pâtes", "Viande et grillades", "Poulet", "Poisson et fruits de mer", "Cuisine asiatique",
            "Cuisine orientale", "Cuisine italienne", "Cuisine française", "Salades", "Desserts", "Boissons");

    static {
        RESTAURANT_TYPES.put("Restaurants classiques", List.of("Restaurant traditionnel", "Restaurant familial",
                "Restaurant gastronomique", "Restaurant moderne", "Restaurant à la carte", "Restaurant buffet"));
        RESTAURANT_TYPES.put("Restauration rapide", List.of("Fast-food", "Fast-casual", "Snack", "Take-away",
                "Street food", "Food truck", "Kiosque alimentaire"));
        RESTAURANT_TYPES.put("Restaurants spécialisés", List.of("Pizzeria", "Burger", "Sandwich", "Shawarma / Kebab",
                "Grillade / Steakhouse", "Poissonnerie / Seafood", "Sushi", "Restaurant végétarien", "Restaurant vegan",
                "Crêperie", "Café / Coffee shop", "Boulangerie", "Pâtisserie", "Glacier", "Jus / Juice bar"));
    }

    public static Set<String> allTypes() {
        Set<String> s = new LinkedHashSet<>();
        RESTAURANT_TYPES.values().forEach(s::addAll);
        return s;
    }
}
