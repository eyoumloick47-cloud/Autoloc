package fr.ece.autoloc.repository;

import fr.ece.autoloc.domain.Employee;
import org.springframework.data.jpa.repository.JpaRepository;

public interface EmployeeRepository extends JpaRepository<Employee, Long> {
}