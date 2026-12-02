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
        apply(a, r);
        return dto(addresses.save(a));
    }

    @Transactional
    public AddressDto update(Long userId, Long id, AddressRequest r) {
        Address a = addresses.findById(id).filter(x -> x.getUser().getId().equals(userId))
                .orElseThrow(() -> ApiException.notFound("Adresse"));
        apply(a, r);
        return dto(addresses.save(a));
    }

    @Transactional
    public void delete(Long userId, Long id) {
        Address a = addresses.findById(id).filter(x -> x.getUser().getId().equals(userId))
                .orElseThrow(() -> ApiException.notFound("Adresse"));
        addresses.delete(a);
    }

    private static void apply(Address a, AddressRequest r) {
        a.setLabel(r.label() == null || r.label().isBlank() ? null : r.label().trim());
        a.setLine(r.line().trim());
        a.setStreet(r.street() == null || r.street().isBlank() ? null : r.street().trim());
        a.setPostalCode(r.postalCode() == null || r.postalCode().isBlank() ? null : r.postalCode().trim());
        a.setApartment(r.apartment() == null || r.apartment().isBlank() ? null : r.apartment().trim());
        a.setCity(r.city() == null || r.city().isBlank() ? null : r.city().trim());
        a.setLatitude(r.latitude());
        a.setLongitude(r.longitude());
    }

    private static AddressDto dto(Address a) {
        return new AddressDto(a.getId(), a.getLabel(), a.getLine(), a.getStreet(), a.getPostalCode(),
                a.getApartment(), a.getCity(), a.getLatitude(), a.getLongitude());
    }
}
