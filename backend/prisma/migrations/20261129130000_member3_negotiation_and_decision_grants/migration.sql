begin;

-- =========================================================
-- 1. Create the NegotiationProposer enum if it is missing
-- =========================================================
do $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_type t
    JOIN pg_namespace n ON n.oid = t.typnamespace
    WHERE n.nspname = 'public'
      AND t.typname = 'NegotiationProposer'
  ) THEN
    CREATE TYPE public."NegotiationProposer" AS ENUM (
      'RAAZIA',
      'CUSTOMER'
    );
  END IF;
END
$$;

-- =========================================================
-- 2. Create NegotiationEntry
-- =========================================================
create table if not exists public."NegotiationEntry" (
  "id" UUID not null,
  "customizationId" UUID not null,
  "proposer" public."NegotiationProposer" not null,
  "proposedPrice" INTEGER not null,
  "note" TEXT,
  "createdAt" TIMESTAMP(3) not null default CURRENT_TIMESTAMP,
  constraint "NegotiationEntry_pkey" primary key ("id"),
  constraint "NegotiationEntry_customizationId_fkey" foreign KEY ("customizationId") references public."Customization" ("id") on delete RESTRICT on update CASCADE
);

create index IF not exists "NegotiationEntry_customizationId_createdAt_idx" on public."NegotiationEntry" ("customizationId", "createdAt");

-- =========================================================
-- 3. NegotiationEntry permissions and RLS
-- =========================================================
alter table public."NegotiationEntry" ENABLE row LEVEL SECURITY;

revoke all PRIVILEGES on table public."NegotiationEntry"
from
  PUBLIC,
  anon,
  authenticated,
  service_role;

revoke all PRIVILEGES on TYPE public."NegotiationProposer"
from
  PUBLIC,
  anon,
  authenticated,
  service_role;

grant
select
,
  INSERT on table public."NegotiationEntry" to farochet_runtime;

grant USAGE on TYPE public."NegotiationProposer" to farochet_runtime;

do $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'NegotiationEntry'
      AND policyname = 'runtime_negotiation_entry_select'
  ) THEN
    CREATE POLICY runtime_negotiation_entry_select
      ON public."NegotiationEntry"
      FOR SELECT
      TO farochet_runtime
      USING (true);
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'NegotiationEntry'
      AND policyname = 'runtime_negotiation_entry_insert'
  ) THEN
    CREATE POLICY runtime_negotiation_entry_insert
      ON public."NegotiationEntry"
      FOR INSERT
      TO farochet_runtime
      WITH CHECK (true);
  END IF;
END
$$;

-- =========================================================
-- 4. Allow the runtime role to decide pending requests
-- =========================================================
grant
update ("status", "updatedAt") on table public."PendingOrderRequest" to farochet_runtime;

do $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'PendingOrderRequest'
      AND policyname = 'runtime_pending_order_request_update'
  ) THEN
    CREATE POLICY runtime_pending_order_request_update
      ON public."PendingOrderRequest"
      FOR UPDATE
      TO farochet_runtime
      USING (true)
      WITH CHECK (true);
  END IF;
END
$$;

-- =========================================================
-- 5. Allow the runtime role to create an Order on acceptance
-- =========================================================
grant INSERT (
  "id",
  "inquiryId",
  "approvedPrice",
  "negotiatedPriceSnapshot",
  "manufacturingStatus",
  "paymentStatus",
  "deliveryStatus",
  "updatedAt"
) on table public."Order" to farochet_runtime;

do $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'Order'
      AND policyname = 'runtime_order_insert'
  ) THEN
    CREATE POLICY runtime_order_insert
      ON public."Order"
      FOR INSERT
      TO farochet_runtime
      WITH CHECK (true);
  END IF;
END
$$;

commit;