package fr.ece.autoloc.repository;

import fr.ece.autoloc.domain.Contract;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ContractRepository extends JpaRepository<Contract, Long> {
}