package fr.ece.autoloc.config;

import fr.ece.autoloc.domain.*;
import fr.ece.autoloc.repository.AgencyRepository;
import fr.ece.autoloc.repository.CustomerRepository;
import fr.ece.autoloc.repository.EmployeeRepository;
import fr.ece.autoloc.repository.EquipmentRepository;
import fr.ece.autoloc.repository.VehicleRepository;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Profile;

import java.math.BigDecimal;
import java.time.LocalDate;

/**
 * Optional demo data, only active with the "dev" profile.
 * Shows cascades: saving a Customer persists Reservation -> Contract -> Payments.
 */
@Slf4j
@Configuration
@Profile("dev")
public class DevDataSeeder {

    @Bean
    CommandLineRunner seedDemoData(AgencyRepository agencyRepository,
                                   EmployeeRepository employeeRepository,
                                   EquipmentRepository equipmentRepository,
                                   VehicleRepository vehicleRepository,
                                   CustomerRepository customerRepository) {
        return args -> {
            if (vehicleRepository.count() > 0) {
                log.info("Demo data already present, skipping seed");
                return;
            }

            Agency agency = new Agency();
            agency.setName("AutoLoc Paris");
            agency.setCity("Paris");
            agency.setAddress("10 rue Sextius Michel");
            agency.setPhone("0102030405");
            agency = agencyRepository.save(agency);

            Employee employee = new Employee();
            employee.setLastName("Martin");
            employee.setFirstName("Lea");
            employee.setRole(EmployeeRole.MANAGER);
            employee.setAgency(agency);
            employeeRepository.save(employee);

            Equipment gps = new Equipment();
            gps.setLabel("GPS");
            gps = equipmentRepository.save(gps);

            Vehicle clio = newVehicle("AB-123-CD", "Renault", "Clio", VehicleCategory.CITY_CAR, "39.90", agency);
            clio.getEquipments().add(gps);
            Maintenance maintenance = new Maintenance();
            maintenance.setStartDate(LocalDate.now().minusDays(10));
            maintenance.setEndDate(LocalDate.now().minusDays(8));
            maintenance.setDescription("Oil change");
            clio.addMaintenance(maintenance);
            clio = vehicleRepository.save(clio);

            vehicleRepository.save(newVehicle("EF-456-GH", "Peugeot", "3008", VehicleCategory.SUV, "79.00", agency));
            vehicleRepository.save(newVehicle("IJ-789-KL", "Renault", "Master", VehicleCategory.UTILITY, "99.00", agency));

            Customer customer = new Customer();
            customer.setLastName("Dupont");
            customer.setFirstName("Jean");
            customer.setEmail("jean.dupont@example.com");
            customer.setPhone("0611223344");
            customer.setLicenceNumber("LIC-0001");
            customer.setRegistrationDate(LocalDate.now());

            Reservation reservation = new Reservation();
            reservation.setStartDate(LocalDate.now().plusDays(1));
            reservation.setEndDate(LocalDate.now().plusDays(4));
            reservation.setStatus(ReservationStatus.CONFIRMED);
            reservation.setVehicle(clio);

            Contract contract = new Contract();
            contract.setSignatureDate(LocalDate.now());
            contract.setTotalAmount(new BigDecimal("119.70"));
            contract.setValid(true);
            contract.addPayment(newPayment("50.00", PaymentMethod.CARD));
            contract.addPayment(newPayment("69.70", PaymentMethod.TRANSFER));

            reservation.attachContract(contract);
            customer.addReservation(reservation);
            customerRepository.save(customer); // cascades down to payments

            log.info("Demo data inserted");
        };
    }

    private static Vehicle newVehicle(String registration, String brand, String model,
                                      VehicleCategory category, String dailyRate, Agency agency) {
        Vehicle vehicle = new Vehicle();
        vehicle.setRegistrationNumber(registration);
        vehicle.setBrand(brand);
        vehicle.setModel(model);
        vehicle.setCategory(category);
        vehicle.setDailyRate(new BigDecimal(dailyRate));
        vehicle.setStatus(VehicleStatus.AVAILABLE);
        vehicle.setAgency(agency);
        return vehicle;
    }

    private static Payment newPayment(String amount, PaymentMethod method) {
        Payment payment = new Payment();
        payment.setAmount(new BigDecimal(amount));
        payment.setPaymentDate(LocalDate.now());
        payment.setPaymentMethod(method);
        return payment;
    }
}