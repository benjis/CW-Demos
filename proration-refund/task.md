# Early Cancellation Refund Proration

### Requirements
- **Scope:** A pure TypeScript library module with zero runtime dependencies (no CLI, no database/IO).
- **Pricing & Billing Cycle:**
  - Monthly subscription priced at **$29.99**.
  - Every billing cycle aligns strictly to a natural calendar month—always starting on the 1st of the month and ending on the last calendar day of that month.
- **Cancellation & Refund Policy:**
  - When a subscriber cancels on a given date within the billing month, service remains active until the end of that cancellation day (so the cancellation day itself is not eligible for a refund).
  - Calculate the prorated refund for the remaining unused portion of that billing month.
