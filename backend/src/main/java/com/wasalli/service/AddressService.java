package com.wasalli.service;

import java.util.List;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.wasalli.domain.Address;
import com.wasalli.dto.Dtos.AddressDto;
import com.wasalli.dto.Dtos.AddressRequest;
import com.wasalli.repo.AddressRepository;
import com.wasalli.repo.UserRepository;
import com.wasalli.web.ApiException;

@Service
public class AddressService {
    private final AddressRepository addresses;
    private final UserRepository users;

    public AddressService(AddressRepository addresses, UserRepository users) {
        this.addresses = addresses;
        this.users = users;
    }

    @Transactional(readOnly = true)
    public List<AddressDto> mine(Long userId) {
        return addresses.findByUserId(userId).stream().map(AddressService::dto).toList();
    }

    @Transactional
    public AddressDto create(Long userId, AddressRequest r) {
        Address a = new Address();
        a.setUser(users.getReferenceById(userId));
        a.setLabel(r.label());
        a.setLine(r.line().trim());
        a.setCity(r.city());
        a.setLatitude(r.latitude());
        a.setLongitude(r.longitude());
        return dto(addresses.save(a));
    }

    @Transactional
    public void delete(Long userId, Long id) {
        Address a = addresses.findById(id).filter(x -> x.getUser().getId().equals(userId))
                .orElseThrow(() -> ApiException.notFound("Adresse"));
        addresses.delete(a);
    }

    private static AddressDto dto(Address a) {
        return new AddressDto(a.getId(), a.getLabel(), a.getLine(), a.getCity(), a.getLatitude(), a.getLongitude());
    }
}
