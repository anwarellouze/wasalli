package com.wasalli.service;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.TreeSet;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.wasalli.domain.Closure;
import com.wasalli.domain.Category;
import com.wasalli.domain.CustomerOrder;
import com.wasalli.domain.Enums.ClosureStatus;
import com.wasalli.domain.Enums.OpeningStatus;
import com.wasalli.domain.Enums.OrderStatus;
import com.wasalli.domain.Enums.RestaurantStatus;
import com.wasalli.domain.Enums.Role;
import com.wasalli.domain.OpeningHour;
import com.wasalli.domain.Product;
import com.wasalli.domain.Restaurant;
import com.wasalli.domain.RestaurantSubscription;
import com.wasalli.domain.User;
import com.wasalli.dto.Dtos.AdminRestaurantCreate;
import com.wasalli.dto.Dtos.ClosedRestaurantRow;
import com.wasalli.dto.Dtos.ClosureDto;
import com.wasalli.dto.Dtos.ClosureRequest;
import com.wasalli.dto.Dtos.InitialProductRequest;
import com.wasalli.dto.Dtos.OpeningHourDto;
import com.wasalli.dto.Dtos.RestaurantDetails;
import com.wasalli.dto.Dtos.RestaurantFields;
import com.wasalli.dto.Dtos.RestaurantStats;
import com.wasalli.dto.Dtos.RestaurantStatusValue;
import com.wasalli.dto.Dtos.RestaurantSummary;
import com.wasalli.dto.Dtos.SubscriptionDto;
import com.wasalli.repo.ClosureRepository;
import com.wasalli.repo.CategoryRepository;
import com.wasalli.repo.OpeningHourRepository;
import com.wasalli.repo.OrderRepository;
import com.wasalli.repo.ProductRepository;
import com.wasalli.repo.RestaurantRepository;
import com.wasalli.repo.ReviewRepository;
import com.wasalli.repo.SubscriptionRepository;
import com.wasalli.repo.UserRepository;
import com.wasalli.service.OpeningService.OpeningInfo;
import com.wasalli.web.ApiException;

/** Recherche publique, gestion du profil/horaires/fermetures (restaurant et admin). */
@Service
public class RestaurantService {
    private static final List<OrderStatus> IN_PROGRESS = List.of(OrderStatus.ACCEPTED, OrderStatus.PREPARING, OrderStatus.READY,
            OrderStatus.ASSIGNED, OrderStatus.PICKED_UP, OrderStatus.ON_DELIVERY);

    private final RestaurantRepository restaurants;
    private final CategoryRepository categories;
    private final OpeningHourRepository hoursRepo;
    private final ClosureRepository closures;
    private final ProductRepository products;
    private final ReviewRepository reviews;
    private final OrderRepository orders;
    private final SubscriptionRepository subscriptions;
    private final UserRepository users;
    private final AuthService auth;
    private final OpeningService opening;
    private final NotificationService notifications;

    public RestaurantService(RestaurantRepository restaurants, CategoryRepository categories,
                             OpeningHourRepository hoursRepo, ClosureRepository closures,
                             ProductRepository products, ReviewRepository reviews, OrderRepository orders,
                             SubscriptionRepository subscriptions, UserRepository users, AuthService auth,
                             OpeningService opening, NotificationService notifications) {
        this.restaurants = restaurants;
        this.categories = categories;
        this.hoursRepo = hoursRepo;
        this.closures = closures;
        this.products = products;
        this.reviews = reviews;
        this.orders = orders;
        this.subscriptions = subscriptions;
        this.users = users;
        this.auth = auth;
        this.opening = opening;
        this.notifications = notifications;
    }

    // ------------------------------------------------------------------ lecture publique

    @Transactional(readOnly = true)
    public List<RestaurantSummary> search(String q, String type, String cuisine, String specialty, String availability,
                                          Double lat, Double lng) {
        // Chargement en mémoire : suffisant pour quelques centaines de restaurants.
        // Au-delà, déplacer les filtres en base / cache Redis (voir README).
        Map<Long, double[]> ratings = ratingMap();
        Set<Long> foodMatches = (q == null || q.isBlank()) ? Set.of() : products.findRestaurantIdsByFood(q.trim());
        String needle = q == null ? "" : q.trim().toLowerCase();
        List<RestaurantSummary> result = new ArrayList<>();
        for (Restaurant r : restaurants.findByStatus(RestaurantStatus.ACTIVE)) {
            if (!needle.isEmpty() && !matchesQuery(r, needle, foodMatches)) continue;
            if (!containsIgnoreCase(r.getTypes(), type)) continue;
            if (!containsIgnoreCase(r.getCuisines(), cuisine)) continue;
            if (!containsIgnoreCase(r.getSpecialties(), specialty)) continue;
            OpeningInfo info = opening.info(r);
            if (!matchesAvailability(info, availability)) continue;
            result.add(summary(r, info, ratings, lat, lng));
        }
        // Les restaurants ouverts d'abord, puis mieux notés, puis plus proches.
        result.sort(Comparator.comparing((RestaurantSummary s) -> !s.canOrder())
                .thenComparing(s -> s.distanceKm() == null ? Double.MAX_VALUE : s.distanceKm())
                .thenComparing(s -> -(s.rating() == null ? 0 : s.rating())));
        return result;
    }

    @Transactional(readOnly = true)
    public RestaurantDetails details(Long id) {
        Restaurant r = get(id);
        return new RestaurantDetails(summary(r, opening.info(r), ratingMap(), null, null), hours(id));
    }

    /** Restaurants similaires (même type ou cuisine) actuellement ouverts (section 11). */
    @Transactional(readOnly = true)
    public List<RestaurantSummary> similarOpen(Long id) {
        Restaurant base = get(id);
        Map<Long, double[]> ratings = ratingMap();
        return restaurants.findByStatus(RestaurantStatus.ACTIVE).stream()
                .filter(r -> !r.getId().equals(id))
                .filter(r -> !Collections.disjoint(r.getTypes(), base.getTypes()) || !Collections.disjoint(r.getCuisines(), base.getCuisines()))
                .map(r -> Map.entry(r, opening.info(r))).filter(e -> e.getValue().canOrder())
                .map(e -> summary(e.getKey(), e.getValue(), ratings, base.getLatitude(), base.getLongitude()))
                .limit(10).toList();
    }

    @Transactional(readOnly = true)
    public List<OpeningHourDto> hours(Long restaurantId) {
        return hoursRepo.findByRestaurantId(restaurantId).stream()
                .sorted(Comparator.comparing(OpeningHour::getDayOfWeek).thenComparing(OpeningHour::getOpenTime))
                .map(h -> new OpeningHourDto(h.getDayOfWeek(), h.getOpenTime(), h.getCloseTime())).toList();
    }

    // ------------------------------------------------------------------ espace restaurant

    @Transactional(readOnly = true)
    public Restaurant ownedBy(Long userId) {
        return restaurants.findByOwnerId(userId).orElseThrow(() -> ApiException.notFound("Restaurant du compte"));
    }

    @Transactional(readOnly = true)
    public RestaurantSummary profile(Long userId) {
        Restaurant r = ownedBy(userId);
        return summary(r, opening.info(r), ratingMap(), null, null);
    }

    @Transactional
    public RestaurantSummary updateProfile(Long restaurantId, RestaurantFields f) {
        Restaurant r = get(restaurantId);
        apply(r, f);
        return summary(restaurants.save(r), opening.info(r), ratingMap(), null, null);
    }

    @Transactional
    public List<OpeningHourDto> setHours(Long restaurantId, List<OpeningHourDto> dtos) {
        Restaurant r = get(restaurantId);
        for (OpeningHourDto d : dtos) {
            if (d.open().equals(d.close())) throw ApiException.badRequest("Heure d'ouverture et de fermeture identiques pour " + d.day());
        }
        hoursRepo.deleteByRestaurantId(restaurantId);
        hoursRepo.flush();
        for (OpeningHourDto d : dtos) {
            OpeningHour h = new OpeningHour();
            h.setRestaurant(r);
            h.setDayOfWeek(d.day());
            h.setOpenTime(d.open());
            h.setCloseTime(d.close());
            hoursRepo.save(h);
        }
        return hours(restaurantId);
    }

    /** Déclare une fermeture immédiate (start absent/passé) ou programmée (sections 9 et 12). */
    @Transactional
    public ClosureDto declareClosure(Long restaurantId, ClosureRequest req) {
        Restaurant r = get(restaurantId);
        LocalDateTime now = opening.now();
        LocalDateTime start = req.startDatetime() == null || req.startDatetime().isBefore(now) ? now : req.startDatetime();
        if (!req.endDatetime().isAfter(start)) throw ApiException.badRequest("La fin de la fermeture doit être postérieure au début");
        boolean immediate = !start.isAfter(now);
        if (immediate) {
            long pending = orders.countByRestaurantIdAndStatusIn(restaurantId, List.of(OrderStatus.PENDING));
            if (pending > 0) {
                throw ApiException.conflict("Traitez d'abord les " + pending + " commande(s) en attente (accepter ou refuser) avant de fermer");
            }
        }
        Closure c = new Closure();
        c.setRestaurant(r);
        c.setStartDatetime(start);
        c.setEndDatetime(req.endDatetime());
        c.setReason(req.reason());
        c.setDescription(req.description());
        c.setStatus(immediate ? ClosureStatus.ACTIVE : ClosureStatus.SCHEDULED);
        c = closures.save(c);
        notifications.notifyAdmins("Fermeture exceptionnelle : " + r.getName(),
                "Motif " + req.reason() + " de " + start + " à " + req.endDatetime());
        return closureDto(c);
    }

    @Transactional
    public ClosureDto cancelClosure(Long restaurantId, Long closureId) {
        Closure c = closures.findById(closureId).filter(x -> x.getRestaurant().getId().equals(restaurantId))
                .orElseThrow(() -> ApiException.notFound("Fermeture"));
        if (c.getStatus() == ClosureStatus.ENDED || c.getStatus() == ClosureStatus.CANCELLED) {
            throw ApiException.conflict("Fermeture déjà terminée ou annulée");
        }
        c.setStatus(ClosureStatus.CANCELLED);
        return closureDto(c);
    }

    @Transactional(readOnly = true)
    public List<ClosureDto> closureHistory(Long restaurantId) {
        return closures.findByRestaurantIdOrderByStartDatetimeDesc(restaurantId).stream().map(this::closureDto).toList();
    }

    @Transactional(readOnly = true)
    public RestaurantStats stats(Long restaurantId) {
        Restaurant r = get(restaurantId);
        LocalDateTime startOfDay = opening.now().toLocalDate().atStartOfDay();
        List<CustomerOrder> today = orders.findByRestaurantIdAndCreatedAtGreaterThanEqual(restaurantId, startOfDay);
        long prep = today.stream().filter(o -> o.getStatus() == OrderStatus.ACCEPTED || o.getStatus() == OrderStatus.PREPARING).count();
        long done = today.stream().filter(o -> o.getStatus() == OrderStatus.DELIVERED).count();
        BigDecimal revenueToday = today.stream().filter(o -> o.getStatus() == OrderStatus.DELIVERED)
                .map(CustomerOrder::getSubtotal).reduce(BigDecimal.ZERO, BigDecimal::add);
        BigDecimal revenueTotal = orders.findByRestaurantIdOrderByCreatedAtDesc(restaurantId).stream()
                .filter(o -> o.getStatus() == OrderStatus.DELIVERED).map(CustomerOrder::getSubtotal).reduce(BigDecimal.ZERO, BigDecimal::add);
        return new RestaurantStats(opening.info(r).status(), today.size(), prep, done, revenueToday, revenueTotal);
    }

    @Transactional(readOnly = true)
    public List<SubscriptionDto> subscriptionsOf(Long restaurantId) {
        return subscriptions.findByRestaurantIdOrderByEndDateDesc(restaurantId).stream().map(this::subDto).toList();
    }

    // ------------------------------------------------------------------ administration

    @Transactional
    public RestaurantSummary adminCreate(AdminRestaurantCreate req) {
        User owner = auth.createUser(req.ownerEmail(), req.ownerPassword(), req.ownerName(), null, Role.RESTAURANT, null);
        Restaurant r = new Restaurant();
        r.setOwner(owner);
        apply(r, req.restaurant());
        r = restaurants.save(r);
        Map<String, Category> categoriesByName = new HashMap<>();
        if (req.initialCategories() != null) {
            for (String categoryName : req.initialCategories()) {
                String name = categoryName.trim();
                String key = name.toLowerCase(Locale.ROOT);
                if (!categoriesByName.containsKey(key)) {
                    Category category = new Category();
                    category.setRestaurant(r);
                    category.setName(name);
                    categoriesByName.put(key, categories.save(category));
                }
            }
        }
        if (req.initialProducts() != null) {
            for (InitialProductRequest initial : req.initialProducts()) {
                Product product = new Product();
                product.setRestaurant(r);
                product.setName(initial.name().trim());
                product.setDescription(initial.description() == null || initial.description().isBlank()
                        ? null : initial.description().trim());
                product.setPrice(initial.price());
                product.setAvailable(true);
                if (initial.categoryName() != null && !initial.categoryName().isBlank()) {
                    Category category = categoriesByName.get(initial.categoryName().trim().toLowerCase(Locale.ROOT));
                    if (category == null) {
                        throw ApiException.badRequest("Catégorie inconnue pour le produit : " + initial.name());
                    }
                    product.setCategory(category);
                }
                products.save(product);
            }
        }
        return summary(r, opening.info(r), ratingMap(), null, null);
    }

    @Transactional(readOnly = true)
    public List<RestaurantSummary> adminList() {
        Map<Long, double[]> ratings = ratingMap();
        return restaurants.findAll().stream().map(r -> summary(r, opening.info(r), ratings, null, null)).toList();
    }

    @Transactional
    public RestaurantSummary adminSetStatus(Long id, RestaurantStatusValue status) {
        Restaurant r = get(id);
        r.setStatus(RestaurantStatus.valueOf(status.name()));
        return summary(r, opening.info(r), ratingMap(), null, null);
    }

    /** Vue admin des restaurants fermés avec motif et dates (section 35). */
    @Transactional(readOnly = true)
    public List<ClosedRestaurantRow> closedOverview() {
        List<ClosedRestaurantRow> rows = new ArrayList<>();
        for (Restaurant r : restaurants.findAll()) {
            OpeningInfo i = opening.info(r);
            if (i.status() == OpeningStatus.OPEN) continue;
            Closure c = i.closure();
            rows.add(new ClosedRestaurantRow(r.getId(), r.getName(), i.status(), i.reopensAt(),
                    c == null ? null : c.getReason(), c == null ? null : c.getStartDatetime(), c == null ? null : c.getEndDatetime()));
        }
        return rows;
    }

    @Transactional(readOnly = true)
    public List<ClosureDto> allClosures() {
        return closures.findAllByOrderByStartDatetimeDesc().stream().map(this::closureDto).toList();
    }

    /** Fait évoluer le statut persisté des fermetures (SCHEDULED -> ACTIVE -> ENDED). */
    @Transactional
    public void refreshClosureStatuses() {
        LocalDateTime now = opening.now();
        for (Closure c : closures.findByStatusIn(List.of(ClosureStatus.SCHEDULED, ClosureStatus.ACTIVE))) {
            if (!now.isBefore(c.getEndDatetime())) c.setStatus(ClosureStatus.ENDED);
            else if (!now.isBefore(c.getStartDatetime())) c.setStatus(ClosureStatus.ACTIVE);
        }
    }

    // ------------------------------------------------------------------ utilitaires

    public Restaurant get(Long id) {
        return restaurants.findById(id).orElseThrow(() -> ApiException.notFound("Restaurant"));
    }

    private void apply(Restaurant r, RestaurantFields f) {
        validateCatalog(f.types(), CatalogData.allTypes(), "type de restaurant");
        validateCatalog(f.cuisines(), new HashSet<>(CatalogData.CUISINES), "cuisine");
        r.setName(f.name().trim());
        r.setDescription(f.description());
        r.setAddress(f.address());
        r.setPhone(f.phone());
        r.setImageUrl(f.imageUrl());
        r.setLatitude(f.latitude());
        r.setLongitude(f.longitude());
        if (f.deliveryFee() != null) r.setDeliveryFee(f.deliveryFee());
        if (f.prepMinutes() != null) r.setPrepMinutes(f.prepMinutes());
        if (f.types() != null) { r.getTypes().clear(); r.getTypes().addAll(f.types()); }
        if (f.cuisines() != null) { r.getCuisines().clear(); r.getCuisines().addAll(f.cuisines()); }
        if (f.specialties() != null) { r.getSpecialties().clear(); r.getSpecialties().addAll(f.specialties()); }
    }

    private static void validateCatalog(Set<String> values, Set<String> allowed, String label) {
        if (values == null) return;
        for (String v : values) {
            if (!allowed.contains(v)) throw ApiException.badRequest("Valeur inconnue pour " + label + " : " + v);
        }
    }

    private Map<Long, double[]> ratingMap() {
        Map<Long, double[]> m = new HashMap<>();
        for (Object[] row : reviews.restaurantRatings()) {
            m.put((Long) row[0], new double[]{((Number) row[1]).doubleValue(), ((Number) row[2]).doubleValue()});
        }
        return m;
    }

    private static boolean containsIgnoreCase(Set<String> set, String wanted) {
        if (wanted == null || wanted.isBlank()) return true;
        return set.stream().anyMatch(s -> s.equalsIgnoreCase(wanted.trim()));
    }

    private static boolean matchesQuery(Restaurant r, String needle, Set<Long> foodMatches) {
        return r.getName().toLowerCase().contains(needle)
                || foodMatches.contains(r.getId())
                || Stream3.any(needle, r.getTypes(), r.getCuisines(), r.getSpecialties());
    }

    private static boolean matchesAvailability(OpeningInfo info, String availability) {
        if (availability == null || availability.isBlank()) return true;
        return switch (availability.toUpperCase()) {
            case "OPEN" -> info.status() == OpeningStatus.OPEN;
            case "CLOSED" -> info.status() != OpeningStatus.OPEN;
            case "LATER" -> info.status() != OpeningStatus.OPEN && info.reopensAt() != null;
            default -> throw ApiException.badRequest("availability doit valoir OPEN, LATER ou CLOSED");
        };
    }

    private RestaurantSummary summary(Restaurant r, OpeningInfo info, Map<Long, double[]> ratings, Double lat, Double lng) {
        double[] rt = ratings.get(r.getId());
        Double rating = rt == null ? null : Math.round(rt[0] * 10) / 10.0;
        Double dist = (lat != null && lng != null && r.getLatitude() != null && r.getLongitude() != null)
                ? Geo.distanceKm(lat, lng, r.getLatitude(), r.getLongitude()) : null;
        return new RestaurantSummary(r.getId(), r.getName(), r.getDescription(), r.getImageUrl(), new TreeSet<>(r.getTypes()),
                new TreeSet<>(r.getCuisines()), new TreeSet<>(r.getSpecialties()), rating, rt == null ? 0 : (int) rt[1],
                r.getDeliveryFee(), r.getPrepMinutes(), info.status(), info.reopensAt(), info.canOrder(), dist,
                r.getStatus(), r.getAddress(), r.getPhone(), r.getLatitude(), r.getLongitude());
    }

    private ClosureDto closureDto(Closure c) {
        return new ClosureDto(c.getId(), c.getRestaurant().getId(), c.getRestaurant().getName(), c.getStartDatetime(),
                c.getEndDatetime(), c.getReason(), c.getDescription(), c.getStatus(), c.getCreatedAt());
    }

    SubscriptionDto subDto(RestaurantSubscription s) {
        return new SubscriptionDto(s.getId(), s.getRestaurant().getId(), s.getRestaurant().getName(), s.getPlan(), s.getPrice(),
                s.getStartDate(), s.getEndDate(), s.getStatus());
    }

    /** Petit utilitaire : recherche d'une sous-chaîne dans plusieurs ensembles. */
    private static final class Stream3 {
        @SafeVarargs
        static boolean any(String needle, Set<String>... sets) {
            for (Set<String> s : sets) for (String v : s) if (v.toLowerCase().contains(needle)) return true;
            return false;
        }
    }
}
