package fr.ece.autoloc.repository;

import fr.ece.autoloc.domain.Customer;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CustomerRepository extends JpaRepository<Customer, Long> {
}