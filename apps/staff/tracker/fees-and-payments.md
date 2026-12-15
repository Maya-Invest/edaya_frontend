# Fees and payments

[Implementation order](README.md) · [Review procedure](guide.md) · [Journeys](journeys.md)

Generated from [the plan](plan.txt) and the Svelte sources. Edit evidence separately. Each modal name is a candidate to check for access, target and tab applicability.

## R078

### 111. Fee catalog · `/finance/fees`

**Verified** · Page · [Evidence](evidence/R078.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r078](live.md#audit-r078)

Categories, creation, exact currency, installments, percentages and due dates.

**Requires** [R035](school-and-reference-data.md#r035) `/configuration/academic` · [R060](academic-structure.md#r060) `/configuration/structure/classes/[id]/profile`

**Unlocks** [R079](fees-and-payments.md#r079) `/finance/fees/[feeId]` · [R073](fees-and-payments.md#r073) `/finance`

**Journeys** [J11](journeys.md#j11)

**Svelte** [`(app)/finance/fees/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/fees/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/finance/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/%2Blayout.svelte) · [`(app)/finance/fees/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/fees/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `finance.fees` · `FINANCIAL_CONFIG_READ`, `PAYMENT_READ`

**authenticated-app** `account-profile`

**finance-fees** `create`, `edit`, `archive`, `activate`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0126` | `/finance/fees` | Liste frais |
| `web.scenario.0127` | `/finance/fees` | Filtre catégorie |
| `web.scenario.0128` | `/finance/fees` | Créer frais (nom, montant, échéances %) |
| `web.scenario.0129` | `/finance/fees` | Éditer / archiver frais |
| `web.scenario.0241` | `/finance/fees` | Navigation directe — contenu visible |
| `web.scenario.0340` | `/finance/fees?modal=create` | Modal deep-link ?modal=create |
| `web.scenario.0381` | `/finance/fees` | Sidebar — lien finance.fees accessible |

## R079

### 112. Fee record · `/finance/fees/[feeId]`

**Verified** · Page · [Evidence](evidence/R079.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [fee-retry](live.md#fee-retry)

Edit, archive, activate, assign to eligible pupils and recover failed billing with no duplicate charge.

**Requires** [R078](fees-and-payments.md#r078) `/finance/fees` · [R106](guardians-and-students.md#r106) `/school/students/[id]/enrollments`

**Unlocks** [R074](fees-and-payments.md#r074) `/finance/billing`

**Journeys** [J11](journeys.md#j11)

**Svelte** [`(app)/finance/fees/[feeId]/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/fees/%5BfeeId%5D/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/finance/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/%2Blayout.svelte) · [`(app)/finance/fees/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/fees/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**finance-fee-detail** `edit`, `archive`, `activate`, `assign-fee`, `retry-billing`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.finance.restructure.3` | `/finance/fees/[feeId]` | Navigation directe — contenu visible |
| `web.finance.restructure.8` | `/finance/fees/[feeId]?modal=assign-fee` | Modal deep-link ?modal=assign-fee |

## R073

### 113. Finance entry · `/finance`

**Verified** · Redirect · [Evidence](evidence/R073.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r073](live.md#audit-r073)

The loader opens Fees. Reconcile the older QA reference to Billing against the actual redirect.

**Requires** [R078](fees-and-payments.md#r078) `/finance/fees`

**Unlocks** None

**Svelte** [`(app)/finance/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/finance/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0125` | `/finance` | Redirect vers /finance/billing |

## R074

### 114. Billing list · `/finance/billing`

**Verified** · Page · [Evidence](evidence/R074.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r074](live.md#audit-r074)

Student and class filters, balances, paging, assignment and refresh after a new charge.

**Requires** [R079](fees-and-payments.md#r079) `/finance/fees/[feeId]` · [R102](guardians-and-students.md#r102) `/school/students`

**Unlocks** [R075](fees-and-payments.md#r075) `/finance/billing/[id]` · [R069](operations-and-dashboard.md#r069) `/configuration/tools` · [R072](operations-and-dashboard.md#r072) `/dashboard`

**Journeys** [J11](journeys.md#j11) · [J15](journeys.md#j15) · [J17](journeys.md#j17)

**Svelte** [`(app)/finance/billing/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/billing/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/finance/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/%2Blayout.svelte) · [`(app)/finance/billing/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/billing/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `finance.billing` · `PAYMENT_READ`

**authenticated-app** `account-profile`

**finance-billing-list** `assign-fee`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0130` | `/finance/billing` | Liste facturations |
| `web.scenario.0131` | `/finance/billing` | Assigner frais à élève |
| `web.scenario.0132` | `/finance/billing` | Ouvrir drawer facturation |
| `web.scenario.0243` | `/finance/billing` | Navigation directe — contenu visible |
| `web.scenario.0341` | `/finance/billing?modal=assign-fee` | Modal deep-link ?modal=assign-fee |
| `web.scenario.0382` | `/finance/billing` | Sidebar — lien finance.billing accessible |

## R075

### 115. Charge overview · `/finance/billing/[id]`

**Verified** · Page · [Evidence](evidence/R075.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r075](live.md#audit-r075)

Amounts, debt, payment, allocation, waiver, adjustment and cancellation. Reconcile uncertain results before retrying.

**Requires** [R074](fees-and-payments.md#r074) `/finance/billing`

**Unlocks** [R080](fees-and-payments.md#r080) `/finance/payment` · [R077](fees-and-payments.md#r077) `/finance/billing/[id]/payments` · [R076](fees-and-payments.md#r076) `/finance/billing/[id]/history`

**Journeys** [J11](journeys.md#j11)

**Svelte** [`(app)/finance/billing/[[id]]/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/billing/%5B%5Bid%5D%5D/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/finance/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/%2Blayout.svelte) · [`(app)/finance/billing/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/billing/%2Blayout.svelte) · [`(app)/finance/billing/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/billing/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**finance-billing-detail** `assign-fee`, `payment`, `allocate`, `unallocate`, `waive`, `adjust`, `cancel`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0133` | `/finance/billing/[id]` | Enregistrer paiement |
| `web.scenario.0134` | `/finance/billing/[id]` | Imputer le solde |
| `web.scenario.0244` | `/finance/billing/[id]` | Navigation directe — contenu visible |
| `web.scenario.0342` | `/finance/billing/[id]?modal=payment` | Modal deep-link ?modal=payment |
| `web.scenario.0343` | `/finance/billing/[id]?modal=allocate` | Modal deep-link ?modal=allocate |
| `web.scenario.0344` | `/finance/billing/[id]?modal=unallocate` | Modal deep-link ?modal=unallocate |

## R080

### 116. Payment ledger · `/finance/payment`

**Verified** · Page · [Evidence](evidence/R080.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r080](live.md#audit-r080)

Search and filter payments, register, reverse, refund and retain receipt, currency and idempotency context.

**Requires** [R075](fees-and-payments.md#r075) `/finance/billing/[id]`

**Unlocks** [R077](fees-and-payments.md#r077) `/finance/billing/[id]/payments` · [R076](fees-and-payments.md#r076) `/finance/billing/[id]/history` · [R069](operations-and-dashboard.md#r069) `/configuration/tools`

**Journeys** [J11](journeys.md#j11) · [J15](journeys.md#j15)

**Svelte** [`(app)/finance/payment/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/payment/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/finance/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/%2Blayout.svelte) · [`(app)/finance/payment/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/payment/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**Sidebar** `finance.payment` · `PAYMENT_READ`

**authenticated-app** `account-profile`

**finance-payments** `payment`, `reverse`, `refund`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0135` | `/finance/payment` | Ledger paiements |
| `web.scenario.0136` | `/finance/payment` | Recherche |
| `web.scenario.0137` | `/finance/payment` | Filtre statut |
| `web.scenario.0138` | `/finance/payment` | Filtre classe |
| `web.scenario.0139` | `/finance/payment` | Extourner un paiement |
| `web.scenario.0242` | `/finance/payment` | Navigation directe — contenu visible |
| `web.scenario.0345` | `/finance/payment?modal=reverse` | Modal deep-link ?modal=reverse |
| `web.scenario.0346` | `/finance/payment?modal=refund` | Modal deep-link ?modal=refund |
| `web.finance.restructure.7` | `/finance/payment?modal=payment` | Modal deep-link ?modal=payment |
| `web.scenario.0383` | `/finance/payment` | Sidebar — lien finance.payment accessible |

## R077

### 117. Applied payments · `/finance/billing/[id]/payments`

**Verified** · Page · [Evidence](evidence/R077.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r077](live.md#audit-r077)

Allocate and unallocate against a charge, check remaining balances, and preserve drawer state.

**Requires** [R075](fees-and-payments.md#r075) `/finance/billing/[id]` · [R080](fees-and-payments.md#r080) `/finance/payment`

**Unlocks** [R107](fees-and-payments.md#r107) `/school/students/[id]/finances` · [R070](fees-and-payments.md#r070) `/configuration/tools/finance-checks`

**Journeys** [J11](journeys.md#j11)

**Svelte** [`(app)/finance/billing/[[id]]/payments/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/billing/%5B%5Bid%5D%5D/payments/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/finance/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/%2Blayout.svelte) · [`(app)/finance/billing/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/billing/%2Blayout.svelte) · [`(app)/finance/billing/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/billing/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**finance-billing-detail** `assign-fee`, `payment`, `allocate`, `unallocate`, `waive`, `adjust`, `cancel`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.finance.restructure.4` | `/finance/billing/[id]/payments` | Navigation directe — contenu visible |

## R076

### 118. Charge history · `/finance/billing/[id]/history`

**Verified** · Page · [Evidence](evidence/R076.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r076](live.md#audit-r076)

Ordered ledger events, reasons, version and permission-sensitive details for the same charge.

**Requires** [R075](fees-and-payments.md#r075) `/finance/billing/[id]` · [R080](fees-and-payments.md#r080) `/finance/payment`

**Unlocks** [R107](fees-and-payments.md#r107) `/school/students/[id]/finances` · [R070](fees-and-payments.md#r070) `/configuration/tools/finance-checks`

**Journeys** [J11](journeys.md#j11)

**Svelte** [`(app)/finance/billing/[[id]]/history/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/billing/%5B%5Bid%5D%5D/history/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/finance/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/%2Blayout.svelte) · [`(app)/finance/billing/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/billing/%2Blayout.svelte) · [`(app)/finance/billing/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/billing/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**finance-billing-detail** `assign-fee`, `payment`, `allocate`, `unallocate`, `waive`, `adjust`, `cancel`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.finance.restructure.5` | `/finance/billing/[id]/history` | Navigation directe — contenu visible |

## R107

### 119. Student finances · `/school/students/[id]/finances`

**Verified** · Tab · [Evidence](evidence/R107.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r107](live.md#audit-r107)

Pupil obligations, transactions, receipts and exact balances. Distinguish unknown, forbidden and zero.

**Requires** [R110](guardians-and-students.md#r110) `/school/students/[id]/profile` · [R077](fees-and-payments.md#r077) `/finance/billing/[id]/payments` · [R076](fees-and-payments.md#r076) `/finance/billing/[id]/history`

**Unlocks** [R018](fees-and-payments.md#r018) `/classes/[classId]/students/[id]/finances`

**Journeys** [J11](journeys.md#j11)

**Svelte** [`(app)/school/students/[[id]]/(tabs)/finances/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%28tabs%29/finances/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/school/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/%2Blayout.svelte) · [`(app)/school/students/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%2Blayout.svelte) · [`(app)/school/students/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/students/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**school-students-detail** `create`, `change-status`, `placement-history`, `report-comments`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `guardian-relationship`, `enrollment-progression`, `subject-selection`, `edit-health`, `change-class`, `link-guardian`, `note`, `edit-note`, `add-absence`, `add-incident`, `generate-document`, `void-document`, `annual-report-card`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0037` | `/school/students/[id]/finances` | Consulter lignes finance |
| `web.scenario.0272` | `/school/students/[id]/finances` | Navigation directe — contenu visible |

## R018

### 120. Class student finances · `/classes/[classId]/students/[id]/finances`

**Verified** · Tab · [Evidence](evidence/R018.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r018](live.md#audit-r018)

Enforce class and pupil scope for the same charges, balances, receipts and actions.

**Requires** [R021](guardians-and-students.md#r021) `/classes/[classId]/students/[id]/profile` · [R107](fees-and-payments.md#r107) `/school/students/[id]/finances`

**Unlocks** None

**Journeys** [J11](journeys.md#j11)

**Svelte** [`(app)/classes/[classId]/students/[[id]]/(tabs)/finances/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%28tabs%29/finances/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/classes/[classId]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/%2Blayout.svelte) · [`(app)/classes/[classId]/students/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%2Blayout.svelte) · [`(app)/classes/[classId]/students/[[id]]/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/classes/%5BclassId%5D/students/%5B%5Bid%5D%5D/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

**class-students-detail** `create`, `change-status`, `placement-history`, `report-comments`, `edit-profile`, `edit-annual-profile`, `remove-annual-profile`, `guardian-relationship`, `enrollment-progression`, `subject-selection`, `edit-health`, `change-class`, `link-guardian`, `note`, `edit-note`, `add-absence`, `add-incident`, `generate-document`, `void-document`, `annual-report-card`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.scenario.0096` | `/classes/[classId]/students/[id]/finances` | Finances |
| `web.scenario.0230` | `/classes/[classId]/students/[id]/finances` | Navigation directe — contenu visible |

## R070

### 121. Finance checks · `/configuration/tools/finance-checks`

**Verified** · Page · [Evidence](evidence/R070.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r070](live.md#audit-r070)

Authorized discrepancies, filters, reconciliation results and explicit corrective actions with safe retry.

**Requires** [R077](fees-and-payments.md#r077) `/finance/billing/[id]/payments` · [R076](fees-and-payments.md#r076) `/finance/billing/[id]/history`

**Unlocks** [R081](fees-and-payments.md#r081) `/finance/reconciliation`

**Journeys** [J11](journeys.md#j11)

**Svelte** [`(app)/configuration/tools/finance-checks/+page.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/tools/finance-checks/%2Bpage.svelte)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/configuration/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/%2Blayout.svelte) · [`(app)/configuration/tools/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/tools/%2Blayout.svelte) · [`(app)/configuration/tools/finance-checks/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/configuration/tools/finance-checks/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.finance.restructure.1` | `/configuration/tools/finance-checks` | Contrôles financiers |
| `web.finance.restructure.2` | `/configuration/tools/finance-checks` | Navigation directe — contenu visible |

## R081

### 122. Legacy reconciliation · `/finance/reconciliation`

**Verified** · Redirect · [Evidence](evidence/R081.json)

✓ Assess · ✓ Fix plan · ✓ Placement · ✓ Build · ✓ Compare

**Seeded Rust** [audit-r081](live.md#audit-r081)

Redirect to finance checks under Tools with the entire query.

**Requires** [R070](fees-and-payments.md#r070) `/configuration/tools/finance-checks`

**Unlocks** None

**Svelte** [`(app)/finance/reconciliation/+page.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/reconciliation/%2Bpage.ts)

**Inherited and shared files** [`(app)/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/%2Blayout.svelte) · [`(app)/finance/+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%28app%29/finance/%2Blayout.svelte) · [`+error.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Berror.svelte) · [`+layout.svelte`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.svelte) · [`+layout.ts`](../../../../edaya_frontend/apps/webapp/src/routes/%2Blayout.ts)

**authenticated-app** `account-profile`

| Scenario | Svelte target | Source check |
|---|---|---|
| `web.finance.restructure.6` | `/finance/reconciliation` | Redirect — cible attendue |
