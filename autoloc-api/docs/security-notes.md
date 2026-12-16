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