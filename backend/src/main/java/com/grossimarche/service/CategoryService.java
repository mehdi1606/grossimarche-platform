package com.grossimarche.service;

import com.grossimarche.config.CacheConfig;
import com.grossimarche.config.StorageProperties;
import com.grossimarche.dto.catalog.CategoryRequest;
import com.grossimarche.dto.catalog.CategoryResponse;
import com.grossimarche.dto.mapper.CategoryMapper;
import com.grossimarche.entity.Category;
import com.grossimarche.entity.Product;
import com.grossimarche.exception.BusinessException;
import com.grossimarche.exception.ConflictException;
import com.grossimarche.exception.ErrorCode;
import com.grossimarche.exception.ResourceNotFoundException;
import com.grossimarche.integration.storage.PublicMedia;
import com.grossimarche.integration.storage.StorageService;
import com.grossimarche.repository.CartItemRepository;
import com.grossimarche.repository.CategoryRepository;
import com.grossimarche.repository.ProductRepository;
import com.grossimarche.repository.ProductTypePriceRepository;
import org.springframework.cache.annotation.CacheEvict;
import org.springframework.cache.annotation.Cacheable;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.Sort;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

/** Category reads (cached) and admin writes (cache-evicting). */
@Service
public class CategoryService {

    private final CategoryRepository categoryRepository;
    private final ProductRepository productRepository;
    private final CartItemRepository cartItemRepository;
    private final ProductTypePriceRepository typePriceRepository;
    private final CatalogueViewer catalogueViewer;
    private final CategoryMapper categoryMapper;
    private final CatalogueTranslator catalogueTranslator;
    private final StorageService storageService;
    private final StorageProperties storageProperties;
    private final PublicMedia media;

    /** What a browser can actually display, and what the storage layer is willing to keep. */
    private static final Set<String> ALLOWED_IMAGE_TYPES =
            Set.of("image/png", "image/jpeg", "image/webp", "image/avif");

    public CategoryService(CategoryRepository categoryRepository, ProductRepository productRepository,
                           ProductTypePriceRepository typePriceRepository,
                           CatalogueViewer catalogueViewer,
                           CategoryMapper categoryMapper,
                           CatalogueTranslator catalogueTranslator,
                           StorageService storageService,
                           StorageProperties storageProperties,
                           PublicMedia media,
                           CartItemRepository cartItemRepository) {
        this.media = media;
        this.cartItemRepository = cartItemRepository;
        this.categoryRepository = categoryRepository;
        this.productRepository = productRepository;
        this.typePriceRepository = typePriceRepository;
        this.catalogueViewer = catalogueViewer;
        this.categoryMapper = categoryMapper;
        this.catalogueTranslator = catalogueTranslator;
        this.storageService = storageService;
        this.storageProperties = storageProperties;
    }

    /**
     * The categories a shopper is offered, and how much each holds.
     *
     * For a signed-in customer: only the categories carrying at least one product priced for
     * their segment, and the count is that segment's rather than the catalogue's. A pastry shop
     * has no business in "Poisson", and showing the aisle only to land them on an empty shelf is
     * worse than not showing it at all. One priced product is enough to bring a category back,
     * so a forgotten price costs that product and never the nine beside it.
     *
     * A visitor with no segment still sees everything, priceless - browsing is what brings
     * people to register.
     *
     * The cache key carries the segment. Keyed on nothing, as it was, the first caller's menu
     * would be served to every other segment: a grocer shown a pastry shop's aisles.
     */
    @Cacheable(value = CacheConfig.CATEGORIES, key = "@catalogueViewer.cacheKey()")
    @Transactional(readOnly = true)
    public List<CategoryResponse> listActive() {
        List<Category> active = categoryRepository.findByActiveTrueOrderByDisplayOrderAsc();
        UUID clientTypeId = catalogueViewer.currentClientTypeId().orElse(null);

        if (clientTypeId == null) {
            return active.stream()
                    .map(c -> categoryMapper.toResponse(c,
                            productRepository.countByCategoryIdAndActiveTrue(c.getId())))
                    .toList();
        }

        Map<UUID, Long> priced = typePriceRepository.countActiveProductsByCategory(clientTypeId)
                .stream()
                .filter(row -> row[0] != null)
                .collect(Collectors.toMap(row -> (UUID) row[0], row -> (Long) row[1]));

        return active.stream()
                .filter(c -> priced.containsKey(c.getId()))
                .map(c -> categoryMapper.toResponse(c, priced.get(c.getId()).intValue()))
                .toList();
    }

    /** Admin listing: every category (active and inactive) ordered for management. */
    @PreAuthorize("hasAnyRole('ADMIN','STORE_MANAGER')")
    @Transactional(readOnly = true)
    public List<CategoryResponse> listAll() {
        return categoryRepository.findAll(Sort.by(Sort.Direction.ASC, "displayOrder")).stream()
                .map(c -> categoryMapper.toResponse(c,
                        productRepository.countByCategoryIdAndActiveTrue(c.getId())))
                .toList();
    }

    @PreAuthorize("hasAnyRole('ADMIN','STORE_MANAGER')")
    @CacheEvict(value = CacheConfig.CATEGORIES, allEntries = true)
    @Transactional
    public CategoryResponse create(CategoryRequest req) {
        if (categoryRepository.existsBySlug(req.slug())) {
            throw new ConflictException("Une catégorie avec ce slug existe déjà.");
        }
        Category category = Category.builder()
                // Translated once here, not on every Arabic page view - see CatalogueTranslator.
                .name(req.name()).nameAr(catalogueTranslator.arabicFor(req.name(), req.nameAr()))
                .slug(req.slug()).icon(req.icon()).imageUrl(media.stored(req.imageUrl()))
                .displayOrder(req.displayOrder()).active(req.active())
                .build();
        return categoryMapper.toResponse(categoryRepository.save(category), 0);
    }

    @PreAuthorize("hasAnyRole('ADMIN','STORE_MANAGER')")
    @CacheEvict(value = CacheConfig.CATEGORIES, allEntries = true)
    @Transactional
    public CategoryResponse update(UUID id, CategoryRequest req) {
        Category category = getById(id);
        // A rename in French makes the stored Arabic describe something else, so it is dropped
        // and translated again - unless the form sent a wording of its own, which always wins.
        boolean renamed = !req.name().equals(category.getName());
        String keep = req.nameAr() != null && !req.nameAr().isBlank()
                ? req.nameAr()
                : (renamed ? null : category.getNameAr());
        category.setName(req.name());
        category.setNameAr(catalogueTranslator.arabicFor(req.name(), keep));
        category.setSlug(req.slug());
        category.setIcon(req.icon());
        category.setImageUrl(media.stored(req.imageUrl()));
        category.setDisplayOrder(req.displayOrder());
        category.setActive(req.active());
        long count = productRepository.countByCategoryIdAndActiveTrue(id);
        return categoryMapper.toResponse(categoryRepository.save(category), count);
    }

    /**
     * Store a picture for a category and hang it on the row.
     *
     * Same rules as a product image - the shop serves both from the same place, and a category
     * tile is as visible on the storefront as a product photograph.
     */
    @PreAuthorize("hasAnyRole('ADMIN','STORE_MANAGER')")
    @CacheEvict(value = CacheConfig.CATEGORIES, allEntries = true)
    @Transactional
    public String uploadImage(UUID id, byte[] content, String contentType, String filename) {
        Category category = getById(id);
        if (contentType == null || !ALLOWED_IMAGE_TYPES.contains(contentType)) {
            throw new BusinessException(ErrorCode.VALIDATION_FAILED,
                    "Type d'image non supporté (png, jpeg, webp, avif attendus).");
        }
        if (content.length == 0 || content.length > storageProperties.maxFileSizeBytes()) {
            throw new BusinessException(ErrorCode.VALIDATION_FAILED,
                    "Fichier vide ou trop volumineux.");
        }
        String url = storageService.store(content, contentType, filename);
        category.setImageUrl(url);
        return url;
    }

    /**
     * Remove a category for good.
     *
     * This used to deactivate instead. The reason was real - {@code products.category_id} is
     * NOT NULL and references this row, so Postgres refuses to delete a category anything
     * points at - but the effect was a back office where "supprimer" quietly meant "masquer"
     * and nothing could ever be taken off the list. Hiding is now its own switch, so this is
     * free to mean what it says: it checks for the refusal and explains it, instead of
     * working around it.
     *
     * Nothing here deletes products. A category standing in the way is a decision for the
     * person at the keyboard, not something to resolve on their behalf.
     */
    @PreAuthorize("hasAnyRole('ADMIN','STORE_MANAGER')")
    @CacheEvict(value = CacheConfig.CATEGORIES, allEntries = true)
    @Transactional
    public void delete(UUID id) {
        delete(id, false);
    }

    /**
     * Remove a category, optionally taking its products with it.
     *
     * {@code withProducts} is the answer to a category that cannot be emptied one product at a
     * time without forty clicks. It is not a way around anything: each product goes by the same
     * rule as a product deleted on its own - baskets cleared, order lines left standing with
     * their frozen name and price - and an offer still holding one of them stops the whole
     * thing, because an offer with a missing component is not an offer.
     *
     * Done here with the repositories rather than by calling ProductService, which depends on
     * this class: the other direction would be a circular dependency Spring refuses to start on.
     */
    @PreAuthorize("hasAnyRole('ADMIN','STORE_MANAGER')")
    @CacheEvict(value = CacheConfig.CATEGORIES, allEntries = true)
    @Transactional
    public void delete(UUID id, boolean withProducts) {
        Category category = getById(id);

        if (withProducts) {
            List<Product> products = productRepository.findByCategoryId(id);
            for (Product product : products) {
                cartItemRepository.deleteByProductId(product.getId());
            }
            try {
                productRepository.deleteAll(products);
                productRepository.flush();
            } catch (DataIntegrityViolationException e) {
                throw new ConflictException(ErrorCode.RESOURCE_IN_USE,
                        "Un produit de cette catégorie est utilisé dans un panier d'offres. "
                                + "Retirez-l'en d'abord, ou masquez la catégorie.");
            }
        }

        long products = productRepository.countByCategoryId(id);
        if (products > 0) {
            throw new ConflictException(ErrorCode.RESOURCE_IN_USE,
                    "Cette catégorie contient " + products + " produit"
                            + (products > 1 ? "s" : "")
                            + ". Déplacez-les ou supprimez-les avant de la supprimer.");
        }
        categoryRepository.delete(category);
    }

    public Category getById(UUID id) {
        return categoryRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Catégorie", id));
    }

    public Category getBySlug(String slug) {
        return categoryRepository.findBySlug(slug)
                .orElseThrow(() -> new ResourceNotFoundException("Catégorie introuvable: " + slug));
    }
}
