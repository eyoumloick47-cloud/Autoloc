# =====================================================================
#  AutoLoc - Lab 2 complete setup (Workshop 1 + JPA associations +
#  Spring Security + Prometheus/Grafana)
#  Usage (from your AutoLoc Git repository folder):
#     powershell -ExecutionPolicy Bypass -File .\autoloc-setup.ps1
# =====================================================================
param([string]$Root = (Get-Location).Path)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # makes downloads much faster in Windows PowerShell 5.1
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Step($m) { Write-Host "`n==> $m" -ForegroundColor Cyan }
function Ok($m)   { Write-Host "    OK  $m" -ForegroundColor Green }
function Warn($m) { Write-Host "    !!  $m" -ForegroundColor Yellow }

# ---------------------------------------------------------------------
Step "1/6 Looking for a JDK 17+"
function Get-JavaMajor([string]$javaExe) {
    try {
        $out = cmd /c "`"$javaExe`" -version 2>&1"
        $line = ($out | Select-Object -First 1) -as [string]
        if ($line -match '"(\d+)') { return [int]$matches[1] }
    } catch {}
    return 0
}
$candidates = @()
if ($env:JAVA_HOME) { $candidates += (Join-Path $env:JAVA_HOME 'bin\java.exe') }
$cmdJava = Get-Command java -ErrorAction SilentlyContinue
if ($cmdJava) { $candidates += $cmdJava.Source }
foreach ($dir in @("$HOME\.jdks", "C:\Program Files\Java", "C:\Program Files\Eclipse Adoptium", "C:\Program Files\Microsoft", "C:\Program Files\Amazon Corretto")) {
    if (Test-Path $dir) {
        $candidates += Get-ChildItem $dir -Directory -ErrorAction SilentlyContinue |
            Sort-Object Name -Descending |
            ForEach-Object { Join-Path $_.FullName 'bin\java.exe' }
    }
}
$javaExe = $null
foreach ($c in $candidates) {
    if ((Test-Path $c) -and ((Get-JavaMajor $c) -ge 17)) { $javaExe = $c; break }
}
if (-not $javaExe) {
    Write-Host "No JDK 17+ found. In IntelliJ: File > Project Structure > SDK > Add SDK > Download JDK (17 or 21), then re-run this script." -ForegroundColor Red
    exit 1
}
$javaHome = Split-Path (Split-Path $javaExe)
$env:JAVA_HOME = $javaHome
$env:Path = "$javaHome\bin;$env:Path"
[Environment]::SetEnvironmentVariable('JAVA_HOME', $javaHome, 'User')
Ok "JAVA_HOME = $javaHome (Java $(Get-JavaMajor $javaExe))"

# ---------------------------------------------------------------------
Step "2/6 Generating the Spring Boot skeleton (start.spring.io)"
$proj = Join-Path $Root 'autoloc-api'
if (Test-Path $proj) {
    $backup = "$proj-backup-$(Get-Date -Format yyyyMMdd-HHmmss)"
    Rename-Item $proj (Split-Path $backup -Leaf)
    Warn "Existing autoloc-api folder moved to $backup (nothing deleted)"
}
$deps = 'web,data-jpa,mysql,lombok,validation,devtools,security,actuator,prometheus'
$url = "https://start.spring.io/starter.zip?type=maven-project&language=java&packaging=jar&javaVersion=17" +
       "&groupId=fr.ece&artifactId=autoloc-api&name=autoloc-api&packageName=fr.ece.autoloc&baseDir=autoloc-api&dependencies=$deps"
$zip = Join-Path $env:TEMP 'autoloc-api.zip'
$usedFallback = $false
try {
    Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing
    Expand-Archive -Path $zip -DestinationPath $Root -Force
    Remove-Item $zip -Force
    Ok "Skeleton with Maven wrapper created in $proj"
} catch {
    Warn "start.spring.io not reachable ($($_.Exception.Message)). Writing a fallback pom.xml instead (no mvnw: run it from IntelliJ)."
    $usedFallback = $true
    New-Item -ItemType Directory -Force -Path $proj | Out-Null
}
# Remove generated main class / tests: replaced by ours (tests would need a running DB)
Get-ChildItem "$proj\src\main\java" -Recurse -Filter '*Application.java' -ErrorAction SilentlyContinue | Remove-Item -Force
if (Test-Path "$proj\src\test") { Remove-Item "$proj\src\test" -Recurse -Force }

# ---------------------------------------------------------------------
Step "3/6 Writing source files, config, docs and monitoring files"
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)   # BOM would break javac ("illegal character \ufeff")
function Write-File([string]$rel, [string]$content) {
    $path = Join-Path $proj $rel
    New-Item -ItemType Directory -Force -Path (Split-Path $path) | Out-Null
    [System.IO.File]::WriteAllText($path, $content, $utf8NoBom)
}
if ($usedFallback) {
Write-File 'pom.xml' @'
<?xml version="1.0" encoding="UTF-8"?>
<project xmlns="http://maven.apache.org/POM/4.0.0" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         xsi:schemaLocation="http://maven.apache.org/POM/4.0.0 https://maven.apache.org/xsd/maven-4.0.0.xsd">
    <modelVersion>4.0.0</modelVersion>
    <parent>
        <groupId>org.springframework.boot</groupId>
        <artifactId>spring-boot-starter-parent</artifactId>
        <version>3.5.0</version>
        <relativePath/>
    </parent>
    <groupId>fr.ece</groupId>
    <artifactId>autoloc-api</artifactId>
    <version>0.0.1-SNAPSHOT</version>
    <name>autoloc-api</name>
    <properties>
        <java.version>17</java.version>
    </properties>
    <dependencies>
        <dependency><groupId>org.springframework.boot</groupId><artifactId>spring-boot-starter-web</artifactId></dependency>
        <dependency><groupId>org.springframework.boot</groupId><artifactId>spring-boot-starter-data-jpa</artifactId></dependency>
        <dependency><groupId>org.springframework.boot</groupId><artifactId>spring-boot-starter-validation</artifactId></dependency>
        <dependency><groupId>org.springframework.boot</groupId><artifactId>spring-boot-starter-security</artifactId></dependency>
        <dependency><groupId>org.springframework.boot</groupId><artifactId>spring-boot-starter-actuator</artifactId></dependency>
        <dependency><groupId>io.micrometer</groupId><artifactId>micrometer-registry-prometheus</artifactId></dependency>
        <dependency><groupId>com.mysql</groupId><artifactId>mysql-connector-j</artifactId><scope>runtime</scope></dependency>
        <dependency><groupId>org.springframework.boot</groupId><artifactId>spring-boot-devtools</artifactId><scope>runtime</scope><optional>true</optional></dependency>
        <dependency><groupId>org.projectlombok</groupId><artifactId>lombok</artifactId><optional>true</optional></dependency>
    </dependencies>
    <build>
        <plugins>
            <plugin>
                <groupId>org.apache.maven.plugins</groupId>
                <artifactId>maven-compiler-plugin</artifactId>
                <configuration>
                    <annotationProcessorPaths>
                        <path><groupId>org.projectlombok</groupId><artifactId>lombok</artifactId><version>${lombok.version}</version></path>
                    </annotationProcessorPaths>
                </configuration>
            </plugin>
            <plugin>
                <groupId>org.springframework.boot</groupId>
                <artifactId>spring-boot-maven-plugin</artifactId>
                <configuration>
                    <excludes><exclude><groupId>org.projectlombok</groupId><artifactId>lombok</artifactId></exclude></excludes>
                </configuration>
            </plugin>
        </plugins>
    </build>
</project>
'@
}
Write-File 'docker-compose.yml' @'
services:
  prometheus:
    image: prom/prometheus:latest
    container_name: autoloc-prometheus
    ports:
      - "9090:9090"
    volumes:
      - ./monitoring/prometheus.yml:/etc/prometheus/prometheus.yml:ro
    extra_hosts:
      - "host.docker.internal:host-gateway"

  grafana:
    image: grafana/grafana:latest
    container_name: autoloc-grafana
    ports:
      - "3000:3000"
    volumes:
      - ./monitoring/grafana/provisioning:/etc/grafana/provisioning:ro
      - ./monitoring/grafana/dashboards:/var/lib/grafana/dashboards:ro
    depends_on:
      - prometheus
'@
Write-File 'docs\fetch-strategy.md' @'
# Fetch and cascade strategy - AutoLoc

General rule: every association is LAZY. `@ManyToOne` / `@OneToOne` are EAGER by default in JPA,
so `fetch = FetchType.LAZY` is set explicitly to avoid loading chains of objects.
When related data is needed outside a transaction, use a fetch join query or a DTO projection.
Cascade REMOVE is only used when the child has no independent lifecycle.

| Association | Mapping / owning side | Fetch | Cascade | Justification |
|---|---|---|---|---|
| Contract -> Payment | `@OneToMany(mappedBy="contract")` / `@ManyToOne`; Payment owns FK | LAZY | ALL + orphanRemoval | Composition: a payment has no meaning without its contract. Deleting the contract, or removing a payment from the list, deletes the payment. |
| Agency -> Vehicle | `@OneToMany(mappedBy="agency")` / `@ManyToOne`; Vehicle owns FK `agency_id` | LAZY | None | Vehicles survive agency deletion (they can be reassigned). |
| Agency -> Employee | `@OneToMany(mappedBy="agency")` / `@ManyToOne`; Employee owns FK `agency_id` | LAZY | None | Employees have their own lifecycle (transfer, HR records). |
| Vehicle <-> Equipment | `@ManyToMany`; Vehicle owns join table `vehicle_equipment` | LAZY | None | Equipment is shared between vehicles; deleting a vehicle must not delete equipment. `Set` avoids duplicates and Hibernate "bag" issues. |
| Customer -> Reservation | `@OneToMany(mappedBy="customer")` / `@ManyToOne`; Reservation owns FK `customer_id` | LAZY | PERSIST | Saving a customer with new reservations saves them too, but deleting a customer must not silently erase the reservation history. |
| Reservation -> Vehicle | `@ManyToOne` (unidirectional); Reservation owns FK `vehicle_id` | LAZY | None | The vehicle is an independent resource. |
| Reservation <-> Contract | `@OneToOne`; Contract owns FK `reservation_id` (unique) | LAZY | ALL on Reservation side | The contract only exists for its reservation (1 - 0..1). Note: LAZY on the inverse side (`mappedBy`) is not truly lazy without bytecode enhancement. |
| Vehicle -> Maintenance | `@OneToMany(mappedBy="vehicle")` / `@ManyToOne`; Maintenance owns FK `vehicle_id` | LAZY | PERSIST | New maintenance records are saved with the vehicle; history is kept, no cascade delete. |

## Guided part observations

- Step 1: with no `@JoinColumn`, Hibernate created the FK column `contract_contract_id` in `payment`
  (property name + `_` + referenced id column). A payment can navigate to its contract, but the contract
  has no field pointing to payments, so the association is unidirectional.
- Step 2: `mappedBy = "contract"` makes `Contract.payments` the inverse side: no new column and no join table.
- Step 3: `CascadeType.ALL` persists new payments when the contract is saved; both sides are kept in sync
  with `Contract.addPayment()`.
- Step 4: with LAZY, loading a contract selects only `contract`; payments are loaded by a second query
  when the collection is accessed (LazyInitializationException if accessed after the transaction).
  With EAGER, payments are loaded at the same time (join or extra select) on every contract read.
  Final configuration: LAZY.
'@
Write-File 'docs\monitoring-notes.md' @'
# Monitoring notes - AutoLoc

## Architecture

Spring Boot app (IntelliJ / Maven, port 8080)
-> Actuator exposes `/actuator/health` and `/actuator/prometheus` (Micrometer Prometheus registry)
-> Prometheus container scrapes `host.docker.internal:8080/actuator/prometheus` every 5 s
-> Grafana container queries Prometheus at `http://prometheus:9090` (Docker service name) and shows the dashboard.

## Dashboard "AutoLoc - Application Monitoring"

| Panel | PromQL | Why |
|---|---|---|
| JVM memory used | `sum(jvm_memory_used_bytes)` | Detect memory leaks / heap pressure |
| CPU usage | `process_cpu_usage` | Load of the Spring Boot process |
| HTTP request rate | `sum(rate(http_server_requests_seconds_count[1m]))` | Traffic in requests per second |
| HTTP response time p95 | `histogram_quantile(0.95, sum by (le) (rate(http_server_requests_seconds_bucket[5m])))` | Latency seen by 95 % of requests |
| Live threads | `jvm_threads_live_threads` | Thread usage of the JVM |

The data source and dashboard are provisioned from `monitoring/grafana/` so they are versioned in Git.

## Issue resolved

Spring Security protected `/actuator/prometheus`, so the Prometheus target was DOWN (401).
Fix: `.requestMatchers("/actuator/health", "/actuator/prometheus").permitAll()` declared before the
broader rules in `SecurityConfig`. (Acceptable only for a local lab; in production use scrape authentication.)
'@
Write-File 'docs\security-notes.md' @'
# Security notes - AutoLoc

## Route rules (SecurityFilterChain)

| Route | Rule |
|---|---|
| `/actuator/health`, `/actuator/prometheus` | permitAll (Prometheus scraping, local lab only) |
| `/api/public/**` | permitAll |
| `/api/admin/**` | role ADMIN |
| `/api/**` | role USER or ADMIN |
| anything else | authenticated |

Authentication: HTTP Basic. Users: `student` (USER) and `admin` (ADMIN), in memory, classroom only.

## Results

| Request | Anonymous | USER | ADMIN |
|---|---|---|---|
| GET /api/public/ping | 200 | 200 | 200 |
| GET /api/hello | 401 | 200 | 200 |
| GET /api/admin/report | 401 | 403 | 200 |

## Answers

- **Why declare `/api/admin/**` before `/api/**`?** Rules are evaluated in order and the first match wins.
  If `/api/**` came first, `/api/admin/report` would match it and any USER could read admin routes.
- **401 vs 403:** 401 Unauthorized = the caller is not authenticated (no or wrong credentials).
  403 Forbidden = the caller is authenticated but does not have the required role.
- **Why BCrypt?** Plain-text passwords are exposed directly if the database or config leaks.
  BCrypt is a slow, salted, one-way hash: the same password gives different hashes and brute force is expensive.
- **Why in-memory users only for this exercise?** They are hard-coded, lost on restart, cannot be managed
  at runtime and the credentials end up in the source code. Fine for a demo, not for production.
- **Loading users from MySQL:** create a `User` entity (username, BCrypt password, enabled) and a `Role`
  entity (`@ManyToMany`), a `UserRepository.findByUsername()`, and a custom `UserDetailsService`
  that maps them to `UserDetails`; then remove the in-memory manager.
'@
Write-File 'generate-traffic.ps1' @'
# Sends requests for ~2 minutes so the Grafana panels move
param([int]$Seconds = 120)
$end = (Get-Date).AddSeconds($Seconds)
$n = 0
while ((Get-Date) -lt $end) {
    curl.exe -s -o NUL "http://localhost:8080/api/public/ping"
    curl.exe -s -o NUL -u student:student123 "http://localhost:8080/api/hello"
    $n += 2
    if ($n % 100 -eq 0) { Write-Host "$n requests sent" }
    Start-Sleep -Milliseconds 100
}
Write-Host "Done: $n requests"
'@
Write-File 'monitoring\grafana\dashboards\autoloc-monitoring.json' @'
{
  "uid": "autoloc-monitoring",
  "title": "AutoLoc - Application Monitoring",
  "schemaVersion": 39,
  "time": {
    "from": "now-5m",
    "to": "now"
  },
  "refresh": "5s",
  "panels": [
    {
      "id": 1,
      "title": "JVM memory used",
      "type": "timeseries",
      "datasource": {
        "type": "prometheus",
        "uid": "prometheus"
      },
      "gridPos": {
        "h": 8,
        "w": 12,
        "x": 0,
        "y": 0
      },
      "fieldConfig": {
        "defaults": {
          "unit": "bytes"
        },
        "overrides": []
      },
      "targets": [
        {
          "refId": "A",
          "datasource": {
            "type": "prometheus",
            "uid": "prometheus"
          },
          "expr": "sum(jvm_memory_used_bytes)"
        }
      ]
    },
    {
      "id": 2,
      "title": "CPU usage",
      "type": "stat",
      "datasource": {
        "type": "prometheus",
        "uid": "prometheus"
      },
      "gridPos": {
        "h": 8,
        "w": 6,
        "x": 12,
        "y": 0
      },
      "fieldConfig": {
        "defaults": {
          "unit": "percentunit"
        },
        "overrides": []
      },
      "targets": [
        {
          "refId": "A",
          "datasource": {
            "type": "prometheus",
            "uid": "prometheus"
          },
          "expr": "process_cpu_usage"
        }
      ]
    },
    {
      "id": 3,
      "title": "HTTP request rate",
      "type": "timeseries",
      "datasource": {
        "type": "prometheus",
        "uid": "prometheus"
      },
      "gridPos": {
        "h": 8,
        "w": 12,
        "x": 0,
        "y": 8
      },
      "fieldConfig": {
        "defaults": {
          "unit": "reqps"
        },
        "overrides": []
      },
      "targets": [
        {
          "refId": "A",
          "datasource": {
            "type": "prometheus",
            "uid": "prometheus"
          },
          "expr": "sum(rate(http_server_requests_seconds_count[1m]))"
        }
      ]
    },
    {
      "id": 4,
      "title": "HTTP response time p95",
      "type": "timeseries",
      "datasource": {
        "type": "prometheus",
        "uid": "prometheus"
      },
      "gridPos": {
        "h": 8,
        "w": 12,
        "x": 12,
        "y": 8
      },
      "fieldConfig": {
        "defaults": {
          "unit": "s"
        },
        "overrides": []
      },
      "targets": [
        {
          "refId": "A",
          "datasource": {
            "type": "prometheus",
            "uid": "prometheus"
          },
          "expr": "histogram_quantile(0.95, sum by (le) (rate(http_server_requests_seconds_bucket[5m])))"
        }
      ]
    },
    {
      "id": 5,
      "title": "Live threads",
      "type": "stat",
      "datasource": {
        "type": "prometheus",
        "uid": "prometheus"
      },
      "gridPos": {
        "h": 8,
        "w": 6,
        "x": 18,
        "y": 0
      },
      "fieldConfig": {
        "defaults": {
          "unit": "short"
        },
        "overrides": []
      },
      "targets": [
        {
          "refId": "A",
          "datasource": {
            "type": "prometheus",
            "uid": "prometheus"
          },
          "expr": "jvm_threads_live_threads"
        }
      ]
    }
  ],
  "tags": [
    "autoloc"
  ]
}
'@
Write-File 'monitoring\grafana\provisioning\dashboards\autoloc.yml' @'
apiVersion: 1
providers:
  - name: AutoLoc
    folder: AutoLoc
    type: file
    options:
      path: /var/lib/grafana/dashboards
'@
Write-File 'monitoring\grafana\provisioning\datasources\prometheus.yml' @'
apiVersion: 1
datasources:
  - name: Prometheus
    uid: prometheus
    type: prometheus
    access: proxy
    url: http://prometheus:9090
    isDefault: true
'@
Write-File 'monitoring\prometheus.yml' @'
global:
  scrape_interval: 5s

scrape_configs:
  - job_name: "autoloc-api"
    metrics_path: "/actuator/prometheus"
    static_configs:
      - targets: ["host.docker.internal:8080"]
'@
Write-File 'src\main\java\fr\ece\autoloc\AutolocApiApplication.java' @'
package fr.ece.autoloc;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;

@SpringBootApplication
public class AutolocApiApplication {

    public static void main(String[] args) {
        SpringApplication.run(AutolocApiApplication.class, args);
    }
}
'@
Write-File 'src\main\java\fr\ece\autoloc\config\DevDataSeeder.java' @'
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
'@
Write-File 'src\main\java\fr\ece\autoloc\config\SecurityConfig.java' @'
package fr.ece.autoloc.config;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.core.userdetails.User;
import org.springframework.security.core.userdetails.UserDetails;
import org.springframework.security.core.userdetails.UserDetailsService;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.provisioning.InMemoryUserDetailsManager;
import org.springframework.security.web.SecurityFilterChain;

@Configuration
public class SecurityConfig {

    @Bean
    public UserDetailsService userDetailsService(PasswordEncoder encoder) {
        // Classroom-only accounts
        UserDetails user = User.withUsername("student")
                .password(encoder.encode("student123"))
                .roles("USER").build();
        UserDetails admin = User.withUsername("admin")
                .password(encoder.encode("admin123"))
                .roles("ADMIN").build();
        return new InMemoryUserDetailsManager(user, admin);
    }

    @Bean
    public PasswordEncoder passwordEncoder() {
        return new BCryptPasswordEncoder();
    }

    @Bean
    public SecurityFilterChain filterChain(HttpSecurity http) throws Exception {
        http.authorizeHttpRequests(auth -> auth
                .requestMatchers("/actuator/health", "/actuator/prometheus").permitAll()
                .requestMatchers("/error").permitAll()
                .requestMatchers("/api/public/**").permitAll()
                .requestMatchers("/api/admin/**").hasRole("ADMIN")
                .requestMatchers("/api/**").hasAnyRole("USER", "ADMIN")
                .anyRequest().authenticated()
        ).httpBasic(basic -> {});
        return http.build();
    }
}
'@
Write-File 'src\main\java\fr\ece\autoloc\domain\Agency.java' @'
package fr.ece.autoloc.domain;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.util.ArrayList;
import java.util.List;

@Entity
@Table(name = "agency")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
public class Agency {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long agencyId;

    @Column(nullable = false, length = 100)
    private String name;

    @Column(nullable = false, length = 50)
    private String city;

    @Column(length = 255)
    private String address;

    @Column(length = 20)
    private String phone;

    // Inverse side: Vehicle owns the FK. No cascade: vehicles survive agency deletion.
    @OneToMany(mappedBy = "agency", fetch = FetchType.LAZY)
    private List<Vehicle> vehicles = new ArrayList<>();

    // Inverse side: Employee owns the FK. No cascade.
    @OneToMany(mappedBy = "agency", fetch = FetchType.LAZY)
    private List<Employee> employees = new ArrayList<>();
}
'@
Write-File 'src\main\java\fr\ece\autoloc\domain\Contract.java' @'
package fr.ece.autoloc.domain;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;

@Entity
@Table(name = "contract")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
public class Contract {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long contractId;

    @Column(nullable = false)
    private LocalDate signatureDate;

    @Column(nullable = false, precision = 10, scale = 2)
    private BigDecimal totalAmount;

    @Column(nullable = false)
    private boolean valid;

    // Owning side of the one-to-one (FK reservation_id, unique)
    @OneToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "reservation_id", unique = true)
    private Reservation reservation;

    // Inverse side: Payment owns the FK. Composition: ALL + orphanRemoval.
    @OneToMany(mappedBy = "contract", cascade = CascadeType.ALL, orphanRemoval = true,
            fetch = FetchType.LAZY)
    private List<Payment> payments = new ArrayList<>();

    public void addPayment(Payment payment) {
        payments.add(payment);
        payment.setContract(this);
    }

    public void removePayment(Payment payment) {
        payments.remove(payment);
        payment.setContract(null);
    }
}
'@
Write-File 'src\main\java\fr\ece\autoloc\domain\Customer.java' @'
package fr.ece.autoloc.domain;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;

@Entity
@Table(name = "customer")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
public class Customer {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long customerId;

    @Column(nullable = false, length = 50)
    private String lastName;

    @Column(nullable = false, length = 50)
    private String firstName;

    @Column(nullable = false, unique = true, length = 100)
    private String email;

    @Column(length = 20)
    private String phone;

    @Column(nullable = false, unique = true, length = 30)
    private String licenceNumber;

    @Column(nullable = false)
    private LocalDate registrationDate;

    // Inverse side: Reservation owns the FK. PERSIST: new reservations are saved with the customer.
    @OneToMany(mappedBy = "customer", cascade = CascadeType.PERSIST, fetch = FetchType.LAZY)
    private List<Reservation> reservations = new ArrayList<>();

    public void addReservation(Reservation reservation) {
        reservations.add(reservation);
        reservation.setCustomer(this);
    }
}
'@
Write-File 'src\main\java\fr\ece\autoloc\domain\Employee.java' @'
package fr.ece.autoloc.domain;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

@Entity
@Table(name = "employee")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
public class Employee {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long employeeId;

    @Column(nullable = false, length = 50)
    private String lastName;

    @Column(nullable = false, length = 50)
    private String firstName;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private EmployeeRole role;

    // Owning side (FK agency_id)
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "agency_id")
    private Agency agency;
}
'@
Write-File 'src\main\java\fr\ece\autoloc\domain\EmployeeRole.java' @'
package fr.ece.autoloc.domain;

public enum EmployeeRole {
    AGENT, MANAGER
}
'@
Write-File 'src\main\java\fr\ece\autoloc\domain\Equipment.java' @'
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
'@
Write-File 'src\main\java\fr\ece\autoloc\domain\Maintenance.java' @'
package fr.ece.autoloc.domain;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.LocalDate;

@Entity
@Table(name = "maintenance")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
public class Maintenance {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long maintenanceId;

    @Column(nullable = false)
    private LocalDate startDate;

    private LocalDate endDate;

    @Column(length = 255)
    private String description;

    // Owning side (FK vehicle_id)
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "vehicle_id")
    private Vehicle vehicle;
}
'@
Write-File 'src\main\java\fr\ece\autoloc\domain\Payment.java' @'
package fr.ece.autoloc.domain;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.math.BigDecimal;
import java.time.LocalDate;

@Entity
@Table(name = "payment")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
public class Payment {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long paymentId;

    @Column(nullable = false, precision = 10, scale = 2)
    private BigDecimal amount;

    @Column(nullable = false)
    private LocalDate paymentDate;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private PaymentMethod paymentMethod;

    // Owning side. No @JoinColumn on purpose (guided step 1): Hibernate names the FK column.
    @ManyToOne(fetch = FetchType.LAZY)
    private Contract contract;
}
'@
Write-File 'src\main\java\fr\ece\autoloc\domain\PaymentMethod.java' @'
package fr.ece.autoloc.domain;

public enum PaymentMethod {
    CARD, CASH, TRANSFER
}
'@
Write-File 'src\main\java\fr\ece\autoloc\domain\Reservation.java' @'
package fr.ece.autoloc.domain;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.LocalDate;

@Entity
@Table(name = "reservation")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
public class Reservation {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long reservationId;

    @Column(nullable = false)
    private LocalDate startDate;

    @Column(nullable = false)
    private LocalDate endDate;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private ReservationStatus status;

    // Owning side (FK customer_id)
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "customer_id")
    private Customer customer;

    // Owning side (FK vehicle_id), unidirectional. No cascade.
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "vehicle_id")
    private Vehicle vehicle;

    // Inverse side: Contract owns the FK. ALL: the contract follows the reservation lifecycle.
    @OneToOne(mappedBy = "reservation", cascade = CascadeType.ALL, fetch = FetchType.LAZY)
    private Contract contract;

    public void attachContract(Contract newContract) {
        this.contract = newContract;
        newContract.setReservation(this);
    }
}
'@
Write-File 'src\main\java\fr\ece\autoloc\domain\ReservationStatus.java' @'
package fr.ece.autoloc.domain;

public enum ReservationStatus {
    PENDING, CONFIRMED, CANCELLED, COMPLETED
}
'@
Write-File 'src\main\java\fr\ece\autoloc\domain\Vehicle.java' @'
package fr.ece.autoloc.domain;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

@Entity
@Table(name = "vehicle")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
public class Vehicle {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long vehicleId;

    @Column(nullable = false, unique = true, length = 20)
    private String registrationNumber;

    @Column(nullable = false, length = 50)
    private String brand;

    @Column(nullable = false, length = 50)
    private String model;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private VehicleCategory category;

    @Column(nullable = false, precision = 10, scale = 2)
    private BigDecimal dailyRate;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private VehicleStatus status;

    // Owning side (FK agency_id). No cascade.
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "agency_id")
    private Agency agency;

    // Owning side of the many-to-many: join table vehicle_equipment. Set + no cascade (shared equipment).
    @ManyToMany(fetch = FetchType.LAZY)
    @JoinTable(name = "vehicle_equipment",
            joinColumns = @JoinColumn(name = "vehicle_id"),
            inverseJoinColumns = @JoinColumn(name = "equipment_id"))
    private Set<Equipment> equipments = new HashSet<>();

    // Inverse side: Maintenance owns the FK. PERSIST: new maintenances are saved with the vehicle.
    @OneToMany(mappedBy = "vehicle", cascade = CascadeType.PERSIST, fetch = FetchType.LAZY)
    private List<Maintenance> maintenances = new ArrayList<>();

    public void addMaintenance(Maintenance maintenance) {
        maintenances.add(maintenance);
        maintenance.setVehicle(this);
    }
}
'@
Write-File 'src\main\java\fr\ece\autoloc\domain\VehicleCategory.java' @'
package fr.ece.autoloc.domain;

public enum VehicleCategory {
    CITY_CAR, SEDAN, SUV, UTILITY
}
'@
Write-File 'src\main\java\fr\ece\autoloc\domain\VehicleStatus.java' @'
package fr.ece.autoloc.domain;

public enum VehicleStatus {
    AVAILABLE, RENTED, MAINTENANCE
}
'@
Write-File 'src\main\java\fr\ece\autoloc\repository\AgencyRepository.java' @'
package fr.ece.autoloc.repository;

import fr.ece.autoloc.domain.Agency;
import org.springframework.data.jpa.repository.JpaRepository;

public interface AgencyRepository extends JpaRepository<Agency, Long> {
}
'@
Write-File 'src\main\java\fr\ece\autoloc\repository\ContractRepository.java' @'
package fr.ece.autoloc.repository;

import fr.ece.autoloc.domain.Contract;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ContractRepository extends JpaRepository<Contract, Long> {
}
'@
Write-File 'src\main\java\fr\ece\autoloc\repository\CustomerRepository.java' @'
package fr.ece.autoloc.repository;

import fr.ece.autoloc.domain.Customer;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CustomerRepository extends JpaRepository<Customer, Long> {
}
'@
Write-File 'src\main\java\fr\ece\autoloc\repository\EmployeeRepository.java' @'
package fr.ece.autoloc.repository;

import fr.ece.autoloc.domain.Employee;
import org.springframework.data.jpa.repository.JpaRepository;

public interface EmployeeRepository extends JpaRepository<Employee, Long> {
}
'@
Write-File 'src\main\java\fr\ece\autoloc\repository\EquipmentRepository.java' @'
package fr.ece.autoloc.repository;

import fr.ece.autoloc.domain.Equipment;
import org.springframework.data.jpa.repository.JpaRepository;

public interface EquipmentRepository extends JpaRepository<Equipment, Long> {
}
'@
Write-File 'src\main\java\fr\ece\autoloc\repository\MaintenanceRepository.java' @'
package fr.ece.autoloc.repository;

import fr.ece.autoloc.domain.Maintenance;
import org.springframework.data.jpa.repository.JpaRepository;

public interface MaintenanceRepository extends JpaRepository<Maintenance, Long> {
}
'@
Write-File 'src\main\java\fr\ece\autoloc\repository\PaymentRepository.java' @'
package fr.ece.autoloc.repository;

import fr.ece.autoloc.domain.Payment;
import org.springframework.data.jpa.repository.JpaRepository;

public interface PaymentRepository extends JpaRepository<Payment, Long> {
}
'@
Write-File 'src\main\java\fr\ece\autoloc\repository\ReservationRepository.java' @'
package fr.ece.autoloc.repository;

import fr.ece.autoloc.domain.Reservation;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ReservationRepository extends JpaRepository<Reservation, Long> {
}
'@
Write-File 'src\main\java\fr\ece\autoloc\repository\VehicleRepository.java' @'
package fr.ece.autoloc.repository;

import fr.ece.autoloc.domain.Vehicle;
import org.springframework.data.jpa.repository.JpaRepository;

public interface VehicleRepository extends JpaRepository<Vehicle, Long> {
}
'@
Write-File 'src\main\java\fr\ece\autoloc\web\controller\SecurityDemoController.java' @'
package fr.ece.autoloc.web.controller;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class SecurityDemoController {

    @GetMapping("/api/public/ping")
    public String publicPing() {
        return "Public endpoint is reachable";
    }

    @GetMapping("/api/hello")
    public String hello() {
        return "Hello, authenticated user";
    }

    @GetMapping("/api/admin/report")
    public String adminReport() {
        return "Confidential admin report";
    }
}
'@
Write-File 'src\main\resources\application-dev.properties' @'
# "dev" profile: inserts demo data at startup (see DevDataSeeder)
logging.level.fr.ece.autoloc=DEBUG
'@
Write-File 'src\main\resources\application.properties' @'
spring.application.name=autoloc-api

# Database connection (password comes from the DB_PASSWORD environment variable)
spring.datasource.url=jdbc:mysql://localhost:3306/autoloc_db?createDatabaseIfNotExist=true&useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC
spring.datasource.username=${DB_USERNAME:root}
spring.datasource.password=${DB_PASSWORD:}

# Hibernate / JPA
spring.jpa.hibernate.ddl-auto=update
spring.jpa.show-sql=true
spring.jpa.properties.hibernate.format_sql=true
spring.jpa.open-in-view=false

# Logs
logging.level.org.hibernate.SQL=DEBUG
logging.level.fr.ece.autoloc=INFO

# Monitoring (Actuator + Prometheus)
management.endpoints.web.exposure.include=health,prometheus
management.endpoint.health.show-details=always
'@
Write-File 'test-security.ps1' @'
# Prints the 200 / 401 / 403 matrix for the Spring Security lab (take your screenshot of this output)
$base = "http://localhost:8080"
$routes = @("/api/public/ping", "/api/hello", "/api/admin/report")
$users = [ordered]@{ "Anonymous" = $null; "USER (student)" = "student:student123"; "ADMIN (admin)" = "admin:admin123" }

$rows = foreach ($r in $routes) {
    $row = [ordered]@{ Request = "GET $r" }
    foreach ($u in $users.Keys) {
        $curlArgs = @("-s", "-o", "NUL", "-w", "%{http_code}")
        if ($users[$u]) { $curlArgs += @("-u", $users[$u]) }
        $row[$u] = (& curl.exe @curlArgs "$base$r")
    }
    [pscustomobject]$row
}
$rows | Format-Table -AutoSize
'@
Write-File 'src\main\java\fr\ece\autoloc\service\.gitkeep' ''
Write-File 'src\main\java\fr\ece\autoloc\web\dto\.gitkeep' ''
Ok "$($(Get-ChildItem $proj -Recurse -File).Count) files in $proj"

# ---------------------------------------------------------------------
Step "4/6 Checking MySQL on localhost:3306"
$mysqlUp = $false
try { $tcp = New-Object Net.Sockets.TcpClient; $tcp.Connect('localhost', 3306); $tcp.Close(); $mysqlUp = $true } catch {}
if ($mysqlUp) { Ok "MySQL is listening" } else {
    Warn "MySQL is NOT reachable on port 3306."
    Warn "Start it: open PowerShell as Administrator ->  Get-Service *mysql* | Start-Service"
    Warn "(or start it from XAMPP / WAMP / MySQL Workbench), then run the app."
}

# ---------------------------------------------------------------------
Step "5/6 Database password"
if (-not $env:DB_PASSWORD) {
    $env:DB_PASSWORD = Read-Host "MySQL root password (press Enter if it is empty)"
}
Ok "DB_PASSWORD set for this PowerShell window only (not written in any file)"

# ---------------------------------------------------------------------
Step "6/6 Done"
Write-Host @"

Project: $proj

Next (same window):
  cd "$proj"
  .\mvnw.cmd spring-boot:run "-Dspring-boot.run.profiles=dev"

Then in a SECOND PowerShell window:
  Set-ExecutionPolicy -Scope Process Bypass -Force
  cd "$proj"
  .\test-security.ps1          # 200/401/403 table -> screenshot
  docker compose up -d          # Prometheus + Grafana
"@ -ForegroundColor White

if ($usedFallback) {
    Warn "Fallback mode: open $proj in IntelliJ (File > Open > pom.xml > Open as Project) and run AutolocApiApplication,"
    Warn "with DB_PASSWORD added in Run > Edit Configurations > Environment variables."
    exit 0
}

$port = Get-NetTCPConnection -LocalPort 8080 -State Listen -ErrorAction SilentlyContinue
if ($port) { Warn "Port 8080 already used by PID $($port[0].OwningProcess). Stop it: Stop-Process -Id $($port[0].OwningProcess) -Force" }

$answer = Read-Host "Start the application now? (Y/n)"
if ($answer -ne 'n') {
    Set-Location $proj
    & .\mvnw.cmd spring-boot:run "-Dspring-boot.run.profiles=dev"
}
