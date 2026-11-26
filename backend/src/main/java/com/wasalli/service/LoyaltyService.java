package com.wasalli.service;

import java.math.BigDecimal;
import java.util.List;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.wasalli.config.WasalliProperties;
import com.wasalli.domain.CustomerOrder;
import com.wasalli.domain.Enums.RewardType;
import com.wasalli.domain.LoyaltyAccount;
import com.wasalli.domain.LoyaltyTransaction;
import com.wasalli.domain.Reward;
import com.wasalli.domain.RewardRedemption;
import com.wasalli.dto.Dtos.LoyaltyDto;
import com.wasalli.dto.Dtos.LoyaltyTxDto;
import com.wasalli.dto.Dtos.RedemptionDto;
import com.wasalli.dto.Dtos.RewardDto;
import com.wasalli.dto.Dtos.RewardRequest;
import com.wasalli.repo.LoyaltyAccountRepository;
import com.wasalli.repo.LoyaltyTransactionRepository;
import com.wasalli.repo.RewardRedemptionRepository;
import com.wasalli.repo.RewardRepository;
import com.wasalli.repo.UserRepository;
import com.wasalli.web.ApiException;

/** Points de fidélité et récompenses (sections 23 et 24). */
@Service
public class LoyaltyService {
    private final LoyaltyAccountRepository accounts;
    private final LoyaltyTransactionRepository txs;
    private final RewardRepository rewards;
    private final RewardRedemptionRepository redemptions;
    private final UserRepository users;
    private final WasalliProperties props;

    public LoyaltyService(LoyaltyAccountRepository accounts, LoyaltyTransactionRepository txs, RewardRepository rewards,
                          RewardRedemptionRepository redemptions, UserRepository users, WasalliProperties props) {
        this.accounts = accounts;
        this.txs = txs;
        this.rewards = rewards;
        this.redemptions = redemptions;
        this.users = users;
        this.props = props;
    }

    @Transactional(readOnly = true)
    public LoyaltyDto account(Long userId) {
        return accounts.findByUserId(userId).map(a -> new LoyaltyDto(a.getPoints(),
                txs.findByAccountIdOrderByCreatedAtDesc(a.getId()).stream()
                        .map(t -> new LoyaltyTxDto(t.getPoints(), t.getReason(), t.getOrderId(), t.getCreatedAt())).toList()))
                .orElse(new LoyaltyDto(0, List.of()));
    }

    @Transactional(readOnly = true)
    public List<RewardDto> catalog() {
        return rewards.findByActiveTrueOrderByPointsCostAsc().stream().map(LoyaltyService::dto).toList();
    }

    @Transactional(readOnly = true)
    public List<RedemptionDto> availableRedemptions(Long userId) {
        return redemptions.findByUserIdAndUsedFalse(userId).stream().map(LoyaltyService::dto).toList();
    }

    /** Échange des points contre une récompense utilisable sur une prochaine commande. */
    @Transactional
    public RedemptionDto redeem(Long userId, Long rewardId) {
        Reward rw = rewards.findById(rewardId).filter(Reward::isActive).orElseThrow(() -> ApiException.notFound("Récompense"));
        LoyaltyAccount acc = lockedAccount(userId);
        if (acc.getPoints() < rw.getPointsCost()) {
            throw ApiException.conflict("Points insuffisants : " + acc.getPoints() + " / " + rw.getPointsCost());
        }
        acc.setPoints(acc.getPoints() - rw.getPointsCost());
        addTx(acc, -rw.getPointsCost(), "Échange : " + rw.getName(), null);
        RewardRedemption r = new RewardRedemption();
        r.setUser(users.getReferenceById(userId));
        r.setReward(rw);
        return dto(redemptions.save(r));
    }

    /** Crédite les points d'une commande livrée (1 DT dépensé hors livraison = 1 point). */
    @Transactional
    public void earn(CustomerOrder o) {
        BigDecimal base = o.getSubtotal().subtract(o.getDiscount()).max(BigDecimal.ZERO);
        int points = base.intValue() * props.loyalty().pointsPerDinar();
        if (points <= 0) return;
        LoyaltyAccount acc = lockedAccount(o.getClient().getId());
        acc.setPoints(acc.getPoints() + points);
        addTx(acc, points, "Commande #" + o.getId(), o.getId());
    }

    // ---- administration

    @Transactional(readOnly = true)
    public List<RewardDto> allRewards() {
        return rewards.findAll().stream().map(LoyaltyService::dto).toList();
    }

    @Transactional
    public RewardDto saveReward(Long id, RewardRequest r) {
        Reward rw = id == null ? new Reward() : rewards.findById(id).orElseThrow(() -> ApiException.notFound("Récompense"));
        rw.setName(r.name().trim());
        rw.setPointsCost(r.pointsCost());
        rw.setType(r.type());
        rw.setValue(r.value() == null ? BigDecimal.ZERO : r.value());
        if (r.active() != null) rw.setActive(r.active());
        if (r.type() != RewardType.FREE_DELIVERY && rw.getValue().signum() <= 0) {
            throw ApiException.badRequest("Une réduction ou un bon doit avoir une valeur positive");
        }
        return dto(rewards.save(rw));
    }

    // ---- internes

    private LoyaltyAccount lockedAccount(Long userId) {
        return accounts.lockByUserId(userId).orElseGet(() -> {
            LoyaltyAccount a = new LoyaltyAccount();
            a.setUser(users.getReferenceById(userId));
            return accounts.save(a);
        });
    }

    private void addTx(LoyaltyAccount acc, int points, String reason, Long orderId) {
        LoyaltyTransaction t = new LoyaltyTransaction();
        t.setAccount(acc);
        t.setPoints(points);
        t.setReason(reason);
        t.setOrderId(orderId);
        txs.save(t);
    }

    static RewardDto dto(Reward r) {
        return new RewardDto(r.getId(), r.getName(), r.getPointsCost(), r.getType(), r.getValue(), r.isActive());
    }

    static RedemptionDto dto(RewardRedemption r) {
        return new RedemptionDto(r.getId(), dto(r.getReward()), r.isUsed(), r.getCreatedAt());
    }
}
