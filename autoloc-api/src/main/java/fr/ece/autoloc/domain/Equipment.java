package fr.ece.autoloc.domain;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.util.HashSet;
import java.util.Set;

@Entity
@Table(name = "equipment")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
public class Equipment {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long equipmentId;

    @Column(nullable = false, length = 100)
    private String label;

    // Inverse side of Vehicle.equipments
    @ManyToMany(mappedBy = "equipments", fetch = FetchType.LAZY)
    private Set<Vehicle> vehicles = new HashSet<>();
}