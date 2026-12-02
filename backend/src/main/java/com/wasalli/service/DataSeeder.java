package com.wasalli.service;

import java.math.BigDecimal;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.Set;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import com.wasalli.config.WasalliProperties;
import com.wasalli.domain.Category;
import com.wasalli.domain.Enums.AccountStatus;
import com.wasalli.domain.Enums.RewardType;
import com.wasalli.domain.Enums.Role;
import com.wasalli.domain.Enums.SubscriptionStatus;
import com.wasalli.domain.OpeningHour;
import com.wasalli.domain.Product;
import com.wasalli.domain.ProductOption;
import com.wasalli.domain.ProductOptionValue;
import com.wasalli.domain.Restaurant;
import com.wasalli.domain.RestaurantSubscription;
import com.wasalli.domain.Reward;
import com.wasalli.domain.User;
import com.wasalli.repo.CategoryRepository;
import com.wasalli.repo.OpeningHourRepository;
import com.wasalli.repo.ProductOptionRepository;
import com.wasalli.repo.ProductRepository;
import com.wasalli.repo.RestaurantRepository;
import com.wasalli.repo.RewardRepository;
import com.wasalli.repo.SubscriptionRepository;
import com.wasalli.repo.UserRepository;

/** Données initiales : compte administrateur, récompenses (section 24) et, en développement, un jeu de démonstration. */
@Component
public class DataSeeder implements ApplicationRunner {
    private static final Logger log = LoggerFactory.getLogger(DataSeeder.class);

    private final WasalliProperties props;
    private final AuthService auth;
    private final UserRepository users;
    private final RewardRepository rewards;
    private final RestaurantRepository restaurants;
    private final OpeningHourRepository hours;
    private final CategoryRepository categories;
    private final ProductRepository products;
    private final ProductOptionRepository options;
    private final SubscriptionRepository subscriptions;
    private final PasswordEncoder encoder;

    public DataSeeder(WasalliProperties props, AuthService auth, UserRepository users, RewardRepository rewards,
                      RestaurantRepository restaurants, OpeningHourRepository hours, CategoryRepository categories,
                      ProductRepository products,
                      ProductOptionRepository options, SubscriptionRepository subscriptions, PasswordEncoder encoder) {
        this.props = props;
        this.auth = auth;
        this.users = users;
        this.rewards = rewards;
        this.restaurants = restaurants;
        this.hours = hours;
        this.categories = categories;
        this.products = products;
        this.options = options;
        this.subscriptions = subscriptions;
        this.encoder = encoder;
    }

    @Override
    @Transactional
    public void run(ApplicationArguments args) {
        seedAdmin();
        seedRewards();
        if (props.seedDemoData()) seedDemo();
    }

    private void seedAdmin() {
        String email = props.admin().email();
        String password = props.admin().password();
        if (password == null || password.isBlank()) {
            if (users.findByRole(Role.ADMIN).isEmpty()) log.warn("Aucun administrateur : définir ADMIN_PASSWORD pour créer le compte {}", email);
            return;
        }
        User existing = users.findByEmailIgnoreCase(email).orElse(null);
        if (existing == null) {
            auth.createUser(email, password, "Administrateur", null, Role.ADMIN, null);
            log.info("Compte administrateur créé : {}", email);
            return;
        }
        existing.setPasswordHash(encoder.encode(password));
        existing.setRole(Role.ADMIN);
        existing.setAccountStatus(AccountStatus.ACTIVE);
        users.save(existing);
        log.info("Compte administrateur synchronisé : {}", email);
    }

    private void seedRewards() {
        if (rewards.count() > 0) return;
        reward("Livraison gratuite", 100, RewardType.FREE_DELIVERY, "0");
        reward("Réduction 5 DT", 250, RewardType.DISCOUNT, "5");
        reward("Réduction 10 DT", 500, RewardType.DISCOUNT, "10");
        reward("Bon d'achat 20 DT", 1000, RewardType.VOUCHER, "20");
    }

    private void reward(String name, int cost, RewardType type, String value) {
        Reward r = new Reward();
        r.setName(name);
        r.setPointsCost(cost);
        r.setType(type);
        r.setValue(new BigDecimal(value));
        rewards.save(r);
    }

    /** Jeu de démonstration (profil dev) : un restaurant ouvert avec menu et abonnement, un client, un livreur. */
    private void seedDemo() {
        if (users.existsByEmailIgnoreCase("resto@wasalli.tn")) return;
        User owner = auth.createUser("resto@wasalli.tn", "Demo12345!", "Gérant Fouchy Food", "+21620000001", Role.RESTAURANT, null);
        auth.createUser("client@wasalli.tn", "Demo12345!", "Client Démo", "+21620000002", Role.CLIENT, null);
        auth.createUser("driver@wasalli.tn", "Demo12345!", "Livreur Démo", "+21620000003", Role.DRIVER, "Scooter");

        Restaurant r = new Restaurant();
        r.setOwner(owner);
        r.setName("Fouchy Food");
        r.setDescription("Pizzas, sandwichs et cuisine tunisienne");
        r.setAddress("Avenue Habib Bourguiba, Tunis");
        r.setLatitude(36.8008);
        r.setLongitude(10.1800);
        r.getTypes().addAll(Set.of("Pizzeria", "Fast-food"));
        r.getCuisines().add("Tunisienne");
        r.getSpecialties().addAll(Set.of("Pizza", "Sandwich", "Makloub", "Ojja", "Pâtes"));
        r = restaurants.save(r);

        for (DayOfWeek d : DayOfWeek.values()) {
            OpeningHour h = new OpeningHour();
            h.setRestaurant(r);
            h.setDayOfWeek(d);
            h.setOpenTime(LocalTime.of(11, 0));
            h.setCloseTime(LocalTime.of(23, 0));
            hours.save(h);
        }

        RestaurantSubscription s = new RestaurantSubscription();
        s.setRestaurant(r);
        s.setPlan("Annuel");
        s.setPrice(new BigDecimal("600"));
        s.setStartDate(LocalDate.now().minusDays(1));
        s.setEndDate(LocalDate.now().plusYears(1));
        s.setStatus(SubscriptionStatus.ACTIVE);
        subscriptions.save(s);

        Category pizza = category(r, "Pizza", 1);
        Category burgers = category(r, "Burgers", 2);
        product(r, pizza, "Margherita", "9");
        product(r, pizza, "4 Fromages", "13");
        Product chicken = product(r, burgers, "Burger Chicken", "12");
        option(chicken, "Pain", false, true, new String[]{"Normal", "0"}, new String[]{"Complet", "0"});
        option(chicken, "Fromage", false, false, new String[]{"Cheddar", "0"}, new String[]{"Mozzarella", "0"});
        option(chicken, "Suppléments", true, false, new String[]{"Fromage", "1"}, new String[]{"Frites", "3"}, new String[]{"Sauce", "0.5"});
        log.info("Données de démonstration créées (resto@/client@/driver@wasalli.tn, mot de passe Demo12345!)");
    }

    private Category category(Restaurant r, String name, int order) {
        Category c = new Category();
        c.setRestaurant(r);
        c.setName(name);
        c.setSortOrder(order);
        return categories.save(c);
    }

    private Product product(Restaurant r, Category c, String name, String price) {
        Product p = new Product();
        p.setRestaurant(r);
        p.setCategory(c);
        p.setName(name);
        p.setPrice(new BigDecimal(price));
        return products.save(p);
    }

    private void option(Product p, String name, boolean multiple, boolean required, String[]... values) {
        ProductOption o = new ProductOption();
        o.setProduct(p);
        o.setName(name);
        o.setMultiple(multiple);
        o.setRequired(required);
        for (String[] v : values) {
            ProductOptionValue val = new ProductOptionValue();
            val.setOption(o);
            val.setName(v[0]);
            val.setExtraPrice(new BigDecimal(v[1]));
            o.getValues().add(val);
        }
        options.save(o);
    }
}
