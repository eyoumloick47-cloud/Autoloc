package fr.ece.autoloc.repository;

import fr.ece.autoloc.domain.Payment;
import org.springframework.data.jpa.repository.JpaRepository;

public interface PaymentRepository extends JpaRepository<Payment, Long> {
}