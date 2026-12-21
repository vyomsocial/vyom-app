import {
  mapOneTimePurchase,
  mapSubscriptionPurchase,
  PLAY_PRODUCTS,
  playAccountIdHash,
  resolveTierFromBasePlan,
} from "./google_play_billing.ts";

Deno.test("Play catalog separates the subscription from one-time consumables", () => {
  if (
    PLAY_PRODUCTS.vyom_premium.type !== "subscription" ||
    PLAY_PRODUCTS.vyom_profile_boost.type !== "consumable" ||
    PLAY_PRODUCTS.vyom_call_credits.type !== "consumable"
  ) {
    throw new Error("Play product types do not match the catalog.");
  }
});

Deno.test("active subscription is granted only through its unexpired line item", () => {
  const purchase = mapSubscriptionPurchase(
    {
      subscriptionState: "SUBSCRIPTION_STATE_ACTIVE",
      acknowledgementState: "ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED",
      latestOrderId: "GPA.test-order",
      lineItems: [{
        productId: "vyom_premium",
        expiryTime: "2027-01-01T00:00:00Z",
        autoRenewingPlan: { autoRenewEnabled: true },
      }],
    },
    "vyom_premium",
    new Date("2026-12-20T00:00:00Z"),
  );
  if (
    purchase?.status !== "active" ||
    !purchase.autoRenewing ||
    purchase.orderId !== "GPA.test-order"
  ) {
    throw new Error("Expected an active server-verified subscription.");
  }
});

Deno.test("cancellation preserves access only through the paid expiry", () => {
  const future = mapSubscriptionPurchase(
    {
      subscriptionState: "SUBSCRIPTION_STATE_CANCELED",
      lineItems: [{
        productId: "vyom_premium",
        expiryTime: "2027-01-01T00:00:00Z",
        autoRenewingPlan: { autoRenewEnabled: false },
      }],
    },
    "vyom_premium",
    new Date("2026-12-20T00:00:00Z"),
  );
  const expired = mapSubscriptionPurchase(
    {
      subscriptionState: "SUBSCRIPTION_STATE_CANCELED",
      lineItems: [{
        productId: "vyom_premium",
        expiryTime: "2026-12-19T00:00:00Z",
      }],
    },
    "vyom_premium",
    new Date("2026-12-20T00:00:00Z"),
  );
  if (future?.status !== "cancelled" || expired?.status !== "expired") {
    throw new Error("Cancellation and expiry were not distinguished.");
  }
});

Deno.test("grace period, hold and explicit revoke are distinct states", () => {
  const item = [{
    productId: "vyom_premium",
    expiryTime: "2027-01-01T00:00:00Z",
  }];
  const grace = mapSubscriptionPurchase(
    {
      subscriptionState: "SUBSCRIPTION_STATE_IN_GRACE_PERIOD",
      lineItems: item,
    },
    "vyom_premium",
    new Date("2026-12-20T00:00:00Z"),
  );
  const hold = mapSubscriptionPurchase(
    {
      subscriptionState: "SUBSCRIPTION_STATE_ON_HOLD",
      lineItems: item,
    },
    "vyom_premium",
    new Date("2026-12-20T00:00:00Z"),
  );
  const revoked = mapSubscriptionPurchase(
    {
      subscriptionState: "SUBSCRIPTION_STATE_CANCELED",
      lineItems: item,
    },
    "vyom_premium",
    new Date("2026-12-20T00:00:00Z"),
    true,
  );
  if (
    grace?.status !== "grace_period" ||
    hold?.status !== "on_hold" ||
    revoked?.status !== "revoked"
  ) {
    throw new Error("Subscription recovery states were not mapped correctly.");
  }
});

Deno.test("Google Play account binding uses a stable opaque identifier", async () => {
  const first = await playAccountIdHash(
    "00000000-0000-0000-0000-000000000991",
  );
  const same = await playAccountIdHash(
    "00000000-0000-0000-0000-000000000991",
  );
  const different = await playAccountIdHash(
    "00000000-0000-0000-0000-000000000992",
  );
  if (
    first.length !== 64 ||
    first !== same ||
    first === different ||
    first.includes("00000000")
  ) {
    throw new Error("Play account binding is not deterministic and opaque.");
  }
});

Deno.test("one-time purchases distinguish pending, completed and refunded", () => {
  const purchased = mapOneTimePurchase(
    {
      productId: "vyom_call_credits",
      purchaseState: 0,
      consumptionState: 1,
      acknowledgementState: 1,
      quantity: 3,
    },
    "vyom_call_credits",
  );
  const pending = mapOneTimePurchase(
    { productId: "vyom_profile_boost", purchaseState: 2 },
    "vyom_profile_boost",
  );
  const refunded = mapOneTimePurchase(
    { productId: "vyom_profile_boost", purchaseState: 0 },
    "vyom_profile_boost",
    true,
  );
  if (
    purchased?.status !== "active" ||
    purchased.quantity !== 3 ||
    pending?.status !== "pending" ||
    refunded?.status !== "revoked"
  ) {
    throw new Error("One-time purchase states were not mapped correctly.");
  }
});

Deno.test("purchase verification rejects mismatched products and invalid quantity", () => {
  const mismatched = mapOneTimePurchase(
    { productId: "different_sku", purchaseState: 0 },
    "vyom_profile_boost",
  );
  const invalidQuantity = mapOneTimePurchase(
    {
      productId: "vyom_call_credits",
      purchaseState: 0,
      quantity: 1000,
    },
    "vyom_call_credits",
  );
  if (mismatched !== null || invalidQuantity !== null) {
    throw new Error("A mismatched or invalid purchase was accepted.");
  }
});

Deno.test("VYOM Plus basePlanId maps cleanly to Essential, Pro, and Elite tiers", () => {
  if (
    resolveTierFromBasePlan("essential-149") !== "essential" ||
    resolveTierFromBasePlan("pro-499") !== "pro" ||
    resolveTierFromBasePlan("elite-799") !== "elite" ||
    resolveTierFromBasePlan(null) !== "premium"
  ) {
    throw new Error("VYOM Plus base plan tier mapping failed.");
  }
});

Deno.test("Subscriptions V2 extracts basePlanId, offerId, and 7-day trial state", () => {
  const trialPurchase = mapSubscriptionPurchase(
    {
      subscriptionState: "SUBSCRIPTION_STATE_ACTIVE",
      acknowledgementState: "ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED",
      startTime: "2026-12-21T00:00:00Z",
      latestOrderId: "GPA.trial-1",
      lineItems: [{
        productId: "vyom_premium",
        expiryTime: "2026-12-28T00:00:00Z",
        autoRenewingPlan: { autoRenewEnabled: true },
        offerDetails: {
          basePlanId: "pro-499",
          offerId: "free-trial-7d",
          offerTags: ["free-trial"],
        },
      }],
    },
    "vyom_premium",
    new Date("2026-12-21T12:00:00Z"),
  );
  if (
    trialPurchase?.basePlanId !== "pro-499" ||
    trialPurchase.offerId !== "free-trial-7d" ||
    !trialPurchase.isTrial ||
    trialPurchase.trialEndsAt !== "2026-12-28T00:00:00.000Z"
  ) {
    throw new Error("Expected Subscriptions V2 trial offer details to be extracted.");
  }
});
