package fr.ece.autoloc.repository;

import fr.ece.autoloc.domain.Agency;
import org.springframework.data.jpa.repository.JpaRepository;

public interface AgencyRepository extends JpaRepository<Agency, Long> {
}