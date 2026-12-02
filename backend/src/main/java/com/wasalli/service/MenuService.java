package com.wasalli.service;

import java.math.BigDecimal;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.wasalli.domain.Category;
import com.wasalli.domain.Enums.RestaurantStatus;
import com.wasalli.domain.Product;
import com.wasalli.domain.ProductOption;
import com.wasalli.domain.ProductOptionValue;
import com.wasalli.domain.Restaurant;
import com.wasalli.dto.Dtos.CategoryDto;
import com.wasalli.dto.Dtos.CategoryRequest;
import com.wasalli.dto.Dtos.MenuDto;
import com.wasalli.dto.Dtos.OptionGroupDto;
import com.wasalli.dto.Dtos.OptionGroupRequest;
import com.wasalli.dto.Dtos.OptionValueDto;
import com.wasalli.dto.Dtos.OptionValueRequest;
import com.wasalli.dto.Dtos.ProductDto;
import com.wasalli.dto.Dtos.ProductRequest;
import com.wasalli.dto.Dtos.PublicDishDto;
import com.wasalli.repo.CategoryRepository;
import com.wasalli.repo.ProductOptionRepository;
import com.wasalli.repo.ProductRepository;
import com.wasalli.repo.RestaurantRepository;
import com.wasalli.repo.ReviewRepository;
import com.wasalli.web.ApiException;

/** Catégories, produits, options et suppléments (sections 13 et 14). */
@Service
public class MenuService {
    private final CategoryRepository categories;
    private final ProductRepository products;
    private final ProductOptionRepository options;
    private final RestaurantRepository restaurants;
    private final ReviewRepository reviews;
    private final OpeningService opening;

    public MenuService(CategoryRepository categories, ProductRepository products, ProductOptionRepository options,
                       RestaurantRepository restaurants, ReviewRepository reviews, OpeningService opening) {
        this.categories = categories;
        this.products = products;
        this.options = options;
        this.restaurants = restaurants;
        this.reviews = reviews;
        this.opening = opening;
    }

    @Transactional(readOnly = true)
    public MenuDto menu(Long restaurantId) {
        if (!restaurants.existsById(restaurantId)) throw ApiException.notFound("Restaurant");
        return new MenuDto(
                categories.findByRestaurantIdOrderBySortOrderAsc(restaurantId).stream().map(MenuService::dto).toList(),
                products.findByRestaurantId(restaurantId).stream().map(this::dto).toList());
    }

    @Transactional(readOnly = true)
    public List<PublicDishDto> searchDishes(String q, String category, Long restaurantId) {
        String needle = q == null ? "" : q.trim().toLowerCase();
        String catNeedle = category == null ? "" : category.trim().toLowerCase();
        Map<Long, Double> ratings = new HashMap<>();
        for (Object[] row : reviews.restaurantRatings()) {
            ratings.put((Long) row[0], Math.round(((Number) row[1]).doubleValue() * 10) / 10.0);
        }
        List<Restaurant> activeRestaurants = restaurantId != null
                ? restaurants.findById(restaurantId).filter(r -> r.getStatus() == RestaurantStatus.ACTIVE).stream().toList()
                : restaurants.findByStatus(RestaurantStatus.ACTIVE);
        return activeRestaurants.stream().flatMap(r -> {
            boolean canOrder = opening.info(r).canOrder();
            Double rating = ratings.get(r.getId());
            return products.findByRestaurantId(r.getId()).stream()
                    .filter(Product::isAvailable)
                    .filter(p -> {
                        String catName = p.getCategory() == null ? "" : p.getCategory().getName().toLowerCase();
                        boolean matchQ = needle.isEmpty()
                                || p.getName().toLowerCase().contains(needle)
                                || (p.getDescription() != null && p.getDescription().toLowerCase().contains(needle))
                                || catName.contains(needle)
                                || r.getName().toLowerCase().contains(needle);
                        boolean matchCat = catNeedle.isEmpty() || catName.contains(catNeedle) || p.getName().toLowerCase().contains(catNeedle);
                        return matchQ && matchCat;
                    })
                    .map(p -> {
                        ProductDto pd = dto(p);
                        return new PublicDishDto(pd.id(), r.getId(), r.getName(), rating, r.getDeliveryFee(),
                                r.getPrepMinutes(), canOrder, pd.categoryId(),
                                p.getCategory() == null ? null : p.getCategory().getName(),
                                pd.name(), pd.description(), pd.price(), pd.imageUrl(), pd.available(), pd.options());
                    });
        }).toList();
    }

    @Transactional
    public CategoryDto createCategory(Long restaurantId, CategoryRequest r) {
        Category c = new Category();
        c.setRestaurant(restaurants.getReferenceById(restaurantId));
        fill(c, restaurantId, r);
        return dto(categories.save(c));
    }

    @Transactional
    public CategoryDto updateCategory(Long restaurantId, Long id, CategoryRequest r) {
        Category c = ownedCategory(restaurantId, id);
        if (r.parentId() != null && r.parentId().equals(id)) throw ApiException.badRequest("Une catégorie ne peut pas être son propre parent");
        fill(c, restaurantId, r);
        return dto(c);
    }

    @Transactional
    public void deleteCategory(Long restaurantId, Long id) {
        Category c = ownedCategory(restaurantId, id);
        if (products.findByRestaurantId(restaurantId).stream().anyMatch(p -> p.getCategory() != null && p.getCategory().getId().equals(id))) {
            throw ApiException.conflict("La catégorie contient encore des produits");
        }
        if (categories.findByRestaurantIdOrderBySortOrderAsc(restaurantId).stream().anyMatch(x -> x.getParent() != null && x.getParent().getId().equals(id))) {
            throw ApiException.conflict("La catégorie contient des sous-catégories");
        }
        categories.delete(c);
    }

    @Transactional
    public ProductDto createProduct(Long restaurantId, ProductRequest r) {
        Product p = new Product();
        p.setRestaurant(restaurants.getReferenceById(restaurantId));
        fill(p, restaurantId, r);
        p = products.save(p);
        replaceOptions(p, r.options());
        return dto(p);
    }

    @Transactional
    public ProductDto updateProduct(Long restaurantId, Long id, ProductRequest r) {
        Product p = ownedProduct(restaurantId, id);
        fill(p, restaurantId, r);
        if (r.options() != null) replaceOptions(p, r.options());
        return dto(p);
    }

    @Transactional
    public ProductDto setAvailability(Long restaurantId, Long id, boolean available) {
        Product p = ownedProduct(restaurantId, id);
        p.setAvailable(available);
        return dto(p);
    }

    /** Un produit déjà commandé est conservé (historique) : on le rend simplement indisponible. */
    @Transactional
    public void deleteProduct(Long restaurantId, Long id) {
        Product p = ownedProduct(restaurantId, id);
        try {
            options.findByProductId(id).forEach(options::delete);
            products.delete(p);
            products.flush();
        } catch (org.springframework.dao.DataIntegrityViolationException e) {
            throw ApiException.conflict("Produit déjà commandé : désactivez-le plutôt que de le supprimer");
        }
    }

    // ---------------------------------------------------------------- internes

    private void fill(Category c, Long restaurantId, CategoryRequest r) {
        c.setName(r.name().trim());
        c.setSortOrder(r.sortOrder() == null ? 0 : r.sortOrder());
        c.setParent(r.parentId() == null ? null : ownedCategory(restaurantId, r.parentId()));
    }

    private void fill(Product p, Long restaurantId, ProductRequest r) {
        p.setName(r.name().trim());
        p.setDescription(r.description());
        p.setPrice(r.price());
        p.setImageUrl(r.imageUrl());
        if (r.available() != null) p.setAvailable(r.available());
        p.setCategory(r.categoryId() == null ? null : ownedCategory(restaurantId, r.categoryId()));
    }

    private void replaceOptions(Product p, List<OptionGroupRequest> groups) {
        options.findByProductId(p.getId()).forEach(options::delete);
        options.flush();
        if (groups == null) return;
        for (OptionGroupRequest g : groups) {
            ProductOption o = new ProductOption();
            o.setProduct(p);
            o.setName(g.name().trim());
            o.setMultiple(g.multiple());
            o.setRequired(g.required());
            for (OptionValueRequest v : g.values()) {
                ProductOptionValue val = new ProductOptionValue();
                val.setOption(o);
                val.setName(v.name().trim());
                val.setExtraPrice(v.extraPrice() == null ? BigDecimal.ZERO : v.extraPrice());
                o.getValues().add(val);
            }
            options.save(o);
        }
    }

    private Category ownedCategory(Long restaurantId, Long id) {
        return categories.findById(id).filter(c -> c.getRestaurant().getId().equals(restaurantId))
                .orElseThrow(() -> ApiException.notFound("Catégorie"));
    }

    private Product ownedProduct(Long restaurantId, Long id) {
        return products.findById(id).filter(p -> p.getRestaurant().getId().equals(restaurantId))
                .orElseThrow(() -> ApiException.notFound("Produit"));
    }

    private static CategoryDto dto(Category c) {
        return new CategoryDto(c.getId(), c.getName(), c.getParent() == null ? null : c.getParent().getId(), c.getSortOrder());
    }

    private ProductDto dto(Product p) {
        List<OptionGroupDto> groups = options.findByProductId(p.getId()).stream()
                .map(o -> new OptionGroupDto(o.getId(), o.getName(), o.isMultiple(), o.isRequired(),
                        o.getValues().stream().map(v -> new OptionValueDto(v.getId(), v.getName(), v.getExtraPrice())).toList()))
                .toList();
        return new ProductDto(p.getId(), p.getCategory() == null ? null : p.getCategory().getId(), p.getName(),
                p.getDescription(), p.getPrice(), p.getImageUrl(), p.isAvailable(), groups);
    }
}
