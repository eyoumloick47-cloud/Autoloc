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