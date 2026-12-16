package fr.ece.autoloc.repository;

import fr.ece.autoloc.domain.Equipment;
import org.springframework.data.jpa.repository.JpaRepository;

public interface EquipmentRepository extends JpaRepository<Equipment, Long> {
}