# Deliverable 4 Final Report — Farochet (Raazia's Customer Inquiry, Quotation, and Custom Order Management System)

**Date:** 29 November 2026  
**Baseline Plan:** `plan.md` v3.0  
**Requirements Baseline:** `PRD.md` v1.4  
**Architecture & ADRs:** `architecture.md`, `ADR-001` through `ADR-006`

---

## 1. Implementation Summary (20 Vertical Slices Across 5 Cycles)

All 20 vertical slices assigned across Members 1–4 in `plan.md` are implemented across the React frontend (`frontend/src/`), Express 5 backend (`backend/src/`), and Prisma schema (`backend/prisma/schema.prisma`, with 15 SQL migrations under `backend/prisma/migrations/`).

| Cycle | Member 1 | Member 2 | Member 3 | Member 4 |
|---|---|---|---|---|
| **1 — Foundations** | Product Catalogue Administration (`FR-02`) — Code + tests complete | Authentication & Role Access (`NFR-01`) — Code + tests complete; live email confirmation pending | Inquiry Review & Management (`FR-07`, `FR-08`) — Code + tests complete | Confirmed Order Management foundation (`FR-11`, `FR-14`) — Code + tests complete |
| **2 — Intake** | Raazia Availability Management (`FR-04`) — Code + tests complete | Customer Inquiry Submission (`FR-05`) — Code + tests + live DB check complete | Customization Request Submission (`FR-09`) — Code + tests complete; uses `inMemoryImageStorage.js` | Manufacturing Status Management (`FR-11`, `FR-14`, `FR-17`) — Code + tests complete |
| **3 — Catalogue & Review** | Pricing & Public Discount Management (`FR-02`, `FR-03`) — Code + tests complete | Product Catalogue Browsing (`FR-01`) — Code + tests complete | Customization Request Review (`FR-09`, `FR-10`) — Code + tests complete | Payment Management (`FR-14`, `FR-15`) — Code + tests complete |
| **4 — Customer Tools & Negotiation** | Product Details (`FR-01`, `FR-05`, `FR-09`, `FR-16`) — Code + tests complete | Wishlist Management (`FR-16`) — Code + tests + live migration complete | Quotation & Price Negotiation (`FR-12`, `FR-13`) — Code + tests complete | Delivery Management (`FR-14`, `FR-15`) — Code + tests complete |
| **5 — Complete Lifecycle** | Sales Summary (`FR-18`) — Code + tests complete | Customer Inquiry & Order History (`FR-06`, `FR-08`, `FR-11`, `FR-17`) — Code + tests complete | Request Acceptance & Rejection / Order Handoff (`FR-10`, `FR-11`, `FR-12`) — Code + tests complete | Order Changes & Cancellation (`FR-12`–`FR-15`) — Code + tests complete |

> **Honest verification note:** Code and automated tests are complete for all 20 slices, but live Supabase migration deployment for Cycles 4–5 (`20261123150000_delivery_management`, `20261125120000_order_changes_cancellation`, `20261129130000_member3_negotiation_and_decision_grants`), live private Supabase Storage bucket wiring, full 10-flow live E2E browser QA, and formal human Accept/Revise/Reject sign-offs remain pending.

---

## 2. Architecture & Design Compliance

The implemented system preserves all constraints from `architecture.md`, `AGENTS.md`, `Guardrails.md`, and `ADR-001` through `ADR-006`:

1. **Multi-Tier Layered Architecture (`ADR-001`):**
   - **Presentation Layer (`backend/src/presentation/` & `frontend/src/`):** React views, Express routes/controllers, and centralized authentication/role middleware (`authentication.js`, `authorizeRole.js`). MVC is confined strictly to Presentation. React communicates exclusively with Express `/api/*` endpoints for business data and uses Supabase Auth only for identity/session tokens.
   - **Business Logic Layer (`backend/src/business-logic/`):** Preserves the exact nine distinct components: `product`, `availability`, `pricing`, `inquiry`, `customization`, `order`, `status`, `wishlist`, and `sales-summary`.
   - **Data Access Layer (`backend/src/data-access/repositories/index.ts`):** One centralized Repository encapsulating `@prisma/client` (Prisma 7 + `@prisma/adapter-pg` + `pg`).
2. **Domain & Lifecycle Integrity (`ADR-002`, `ADR-003`, `ADR-005`):**
   - `Inquiry`, `Customization`, `PendingOrderRequest`, and `Order` remain distinct relational models. `PendingOrderRequest` references `Customization` (no redundant `inquiryId`), and `Order` directly references its originating `Inquiry`.
   - `NegotiationEntry` is append-only (`RAAZIA` or `CUSTOMER`, whole-PKR `proposedPrice`, optional `note`, timestamp).
   - `Order` maintains three independent status attributes: `manufacturingStatus` (defaults to `Incomplete`), `paymentStatus` (`NULL` initially), and `deliveryStatus` (`NULL` initially).
   - `PublicDiscount` applies one uniform, positive whole-PKR amount without mutating `Product.basePrice` or leaking customer-specific `NegotiatedPrice` / `ApprovedPrice`.
3. **Centralized Access Control (`ADR-004`):**
   - Express Middleware verifies the Supabase bearer token and loads the persisted `User` role (`RAAZIA` or `CUSTOMER`) via the narrow Repository lookup exception. Business Logic enforces customer-specific record ownership.

---

## 3. Common Closure Principle (CCP) & Cohesion Analysis

The nine Business Logic components and centralized Repository structure align directly with the **Common Closure Principle (CCP)**—classes/modules that change together for the same reason are packaged together:

- **High Cohesion Within Components:**
  - `pricing` changes only when public discount or catalogue pricing rules change (`FR-02`, `FR-03`).
  - `status` changes only when manufacturing, payment, or delivery state rules change (`FR-11`, `FR-14`, `FR-15`).
  - `sales-summary` changes only when `FR-18` PKT date-range or aggregation rules change.
  - `customization` encapsulates the entire pending lifecycle (`Customization`, `PendingOrderRequest`, `NegotiationEntry`, and acceptance/rejection handoff) without polluting `order`.
- **Controlled Cross-Component Coupling:**
  - `sales-summary` depends on `order`'s logical interface (`listOrdersForSalesSummary`) rather than querying `Order` persistence directly.
  - `customization` hands off accepted requests to `order` (`createConfirmedOrder`) in a single atomic transaction while `status` remains the sole writer of `Order` status attributes.
  - All components depend inward on the single Repository interface, isolating Prisma/SQL schema evolution from business rules.

---

## 4. Key Architectural Trade-offs

| Decision | Chosen Approach | Alternative Rejected | Rationale & Trade-off |
|---|---|---|---|
| **Data Access Boundary (`ADR-001`)** | Single centralized Repository (`repositories/index.ts`) | Per-component repositories | Prevents duplicated Prisma clients and enforces a single persistence boundary; trade-off is a larger single repository file (~1,000+ lines) requiring careful sectioning. |
| **Order Status Representation (`ADR-003`)** | Option A: three independent scalar columns on `Order` | Separate status history tables | Simpler atomic updates and queries while guaranteeing independence; trade-off is no built-in status-transition history log (only `OrderPriceRevision` is append-only). |
| **Public Sale Discount (`ADR-005`)** | Single fixed whole-PKR reduction on `PublicDiscount` | Percentage discounts or per-product sales | Guarantees uniform whole-PKR pricing and prevents rounding drift; trade-off is requiring the discount to stay below the lowest listed `Product.basePrice`. |
| **Reference Image Storage (`backend/src/data-access/storage/`)** | `inMemoryImageStorage.js` behind a storage abstraction | Direct live Supabase Storage bucket upload in Cycle 2 | Unblocked local development and automated testing without live Storage credentials; trade-off is that uploaded reference images do not persist across backend restarts until Supabase Storage is wired. |
| **Git Collaboration Workflow** | Direct commits to `main` (`plan.md` Section 16) | Feature branches and pull requests | Minimized branch overhead for a 4-member team; trade-off was occasional rebase conflicts on shared files (`schema.prisma`, `plan.md`, `app.js`). |

---

## 5. Verification & Evaluation

### 5.1 Automated Test & Build Results (Observed 29 November 2026)

- **Backend (`cd backend && npm test`):** **15 test files passed, 229/229 tests passed** (Vitest 5.1.1 + Supertest, including `sales-summary.test.js` 26/26, `orders.test.js` 37/37, `customization.test.js` 24/24, `negotiation.test.js` 21/21, `request-decision.test.js` 21/21, `inquiries.test.js` 19/19, `products.test.js` 17/17, `authentication.test.js` 15/15, `auth-profile-repository.test.js` 11/11, `pricing.test.js` 10/10, `wishlist.test.js` 10/10, `wishlist-repository.test.js` 7/7, `availability.test.js` 5/5, `health.test.js` 4/4, `repository.test.js` 2/2).
- **Frontend (`cd frontend && npm test`):** **10 test files passed, 1 failed (42/44 tests passed)**.
  - **Known failure diagnosis (`AdminShell.test.jsx`):** Both failures (`lines 36 and 50`) are stale test assertions from Cycles 3–4 expecting 5 admin navigation links ending at `Confirmed Orders`, whereas `AdminSidebar.jsx` now renders 6 links ending at `Sales Summary` (`/admin/sales-summary`) added in Member 1 Cycle 5. No production bug is present.
- **Frontend Production Build (`cd frontend && npm run build`):** **Passed** (`117 modules transformed` in 6.92s; Vite emits only a >500 kB chunk-size advisory).

### 5.2 AI-Assisted Process Evaluation

Recorded across `Evidence/AI_Initial_Proposal.md`, `Evidence/AI_Evaluation.md`, `Evidence/Architecture_Refinements.md`, `Evidence/AI_Retest_Results.md`, and `docs/evidence/Workflow_Evidence_Log.md`:
- Early AI validation caught and corrected boundaries between Middleware role authorization vs. Business Logic ownership, technology-neutral persistence naming, and optional test folder organization before implementation began.
- During implementation, human reviews caught and resolved missing `farochet_runtime` SQL grants/RLS policies, atomic rollback gaps in order changes, numeric vs. string form submission in `CustomizationRequestPage.jsx`, and stale merge conflict markers.

---

## 6. Known Limitations & Remaining Gaps

1. **Unapplied Migrations on Shared Supabase DB:** Migrations `20261123150000_delivery_management`, `20261125120000_order_changes_cancellation`, and `20261129130000_member3_negotiation_and_decision_grants` are committed locally and validated in Prisma, but have not been applied and verified end-to-end against the live Supabase PostgreSQL instance in this audit.
2. **In-Memory Reference Image Storage:** `backend/src/app.js` defaults to `createInMemoryImageStorage()`, so customization reference images are not persisted to a private Supabase Storage bucket across server restarts.
3. **Stale `AdminShell.test.jsx` Assertions:** 2 assertions in `frontend/src/components/layout/AdminShell.test.jsx` still assert 5 admin links instead of 6.
4. **Live E2E Browser QA & Formal Human Sign-off:** Full 10-flow live browser walkthroughs (including live Supabase email confirmation for new customer signups) and formal human `Accept / Revise / Reject` decisions for Cycle 5 slices remain pending.
5. **Historical Migration Replay Caveat:** Both `20261119190000_inquiry_management` and `20261119233000_user_roles_and_inquiry_relation` create `Inquiry`, which prevents clean replay onto an empty database without baseline adjustment (already reconciled on the shared migrated database).

---

## 7. Group Contributions Summary

| Member | Primary Ownership & Delivered Slices | Key Verification Evidence |
|---|---|---|
| **Member 1** | Cycle 1 Product Catalogue (`FR-02`), Cycle 2 Availability (`FR-04`), Cycle 3 Pricing & Public Discount (`FR-02`, `FR-03`), Cycle 4 Product Details (`FR-01`, `FR-05`, `FR-09`, `FR-16`), Cycle 5 Sales Summary (`FR-18`) | `products.test.js` (17), `availability.test.js` (5), `pricing.test.js` (10), `sales-summary.test.js` (26), `SalesSummaryPage.jsx`, `ProductDetailsPage.jsx` |
| **Member 2** | Cycle 1 Auth & Role Access (`NFR-01`), Cycle 2 Customer Inquiry Submission (`FR-05`), Cycle 3 Catalogue Browsing (`FR-01`), Cycle 4 Wishlist (`FR-16`), Cycle 5 Customer Inquiry History (`FR-06`, `FR-08`) | `authentication.test.js` (15), `auth-profile-repository.test.js` (11), `wishlist.test.js` (10), `wishlist-repository.test.js` (7), `CustomerInquiryPage.test.jsx` (12), `CustomerWishlistPage.test.jsx` (9), `AdminShell` responsive drawer |
| **Member 3** | Cycle 1 Inquiry Review (`FR-07`, `FR-08`), Cycle 2 Customization Submission (`FR-09` + 15 MB/quantity bugfix), Cycle 3 Customization Review (`FR-09`, `FR-10`), Cycle 4 Quotation & Negotiation (`FR-12`, `FR-13`), Cycle 5 Request Decision & Order Handoff (`FR-10`–`FR-12`) | `inquiries.test.js` (19), `customization.test.js` (24), `negotiation.test.js` (21), `request-decision.test.js` (21), `CustomizationRequestPage.test.jsx` (1) |
| **Member 4** | Architecture/AI Validation (`Evidence/`), Cycle 1 Confirmed Orders foundation (`FR-11`, `FR-14`), Cycle 2 Manufacturing Status (`FR-11`, `FR-14`, `FR-17`), Cycle 3 Payment Management (`FR-14`, `FR-15`), Cycle 4 Delivery Management (`FR-14`, `FR-15`), Cycle 5 Order Changes & Cancellation (`FR-12`–`FR-15`) | `orders.test.js` (37), `OrderManagementPage.test.jsx` (7), `CustomerOrdersPage.test.jsx` (2), `Evidence/AI_*.md`, `OrderPriceRevision` & cancellation audit |
